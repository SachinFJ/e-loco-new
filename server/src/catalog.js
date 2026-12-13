import { Router } from 'express';
import Fuse from 'fuse.js';
import { z } from 'zod';
import { requireSession } from './auth.js';
import { cleanContent, families, sections, searchableText, titleKey } from './content.js';
import { pool, transaction } from './db.js';
import { writeCatalog } from './catalog-writes.js';

export const catalog = Router();
export const admin = Router();
const fields = `id, article_key AS "articleKey", locale, family, section, title,
  fault_groups AS "faultGroups", directory_group AS "directoryGroup",
  directory_order AS "directoryOrder", quiz_data AS quiz,
  fault_code AS code, body_html AS html, search_text AS "searchText", source_label AS source,
  source_file AS "sourceFile", published, edited_at AS "editedAt"`;

function publicEntry(entry) {
  return {
    ...entry,
    faultGroups: JSON.parse(entry.faultGroups),
    quiz: JSON.parse(entry.quiz),
    published: Boolean(entry.published),
  };
}

catalog.use(requireSession());
catalog.get('/snapshot', async (req, res) => {
  const since = /^\d+$/.test(req.query.since || '') ? Number(req.query.since) : -1;
  const snapshot = await transaction(async (client) => {
    const [[{ revision }]] = await client.query('SELECT revision FROM tsd_catalog WHERE id = 1');
    if (revision === since) return null;
    const [entries] = await client.query(
      `SELECT ${fields} FROM tsd_entries WHERE published ORDER BY family, section, title, id`,
    );
    const [media] = await client.query('SELECT id FROM tsd_media ORDER BY id');
    return { revision, entries: entries.map(publicEntry), media: media.map(({ id }) => id) };
  }, { snapshot: true });
  if (!snapshot) return res.sendStatus(304);
  return res.json(snapshot);
});

catalog.get('/media/:id', async (req, res) => sendMedia(req, res));
admin.use(requireSession('admin'));
admin.get('/media/:id', async (req, res) => sendMedia(req, res));

async function sendMedia(req, res) {
  if (!/^[0-9a-f]{64}$/.test(req.params.id)) return res.sendStatus(404);
  const [[media]] = await pool.execute('SELECT content_type, bytes FROM tsd_media WHERE id = ?', [req.params.id]);
  if (!media) return res.sendStatus(404);
  return res.type(media.content_type).set('Cache-Control', 'private, max-age=86400, immutable').send(media.bytes);
}

let searchIndex;
async function adminEntries() {
  const [[{ revision }]] = await pool.query('SELECT revision FROM tsd_catalog WHERE id = 1');
  if (searchIndex?.revision === revision) return searchIndex;
  const [rows] = await pool.query(
    `SELECT id, title, locale, family, section, published, fault_code AS code, quiz_data IS NOT NULL AS isQuiz,
      article_key AS "articleKey", edited_at AS "editedAt"
     FROM tsd_entries ORDER BY lower(title), id`,
  );
  const entries = rows.map((entry) => ({
    ...entry, published: Boolean(entry.published),
    searchTitle: titleKey(entry.title), searchCode: titleKey(entry.code).replaceAll(' ', ''),
  }));
  searchIndex = {
    revision, entries,
    fuse: new Fuse(entries, {
      keys: [{ name: 'searchTitle', weight: 2 }, { name: 'searchCode', weight: 1 }],
      threshold: 0.35, ignoreLocation: true,
    }),
  };
  return searchIndex;
}

const listQuery = z.object({
  q: z.string().trim().max(100).default(''),
  family: z.enum(families).optional(),
  locale: z.enum(['en', 'hi']).optional(),
  kind: z.enum(['topic', 'quiz']).optional(),
  status: z.enum(['published', 'draft']).optional(),
  page: z.coerce.number().int().min(1).max(1000).default(1),
});

admin.get('/entries', async (req, res) => {
  const input = listQuery.safeParse(req.query);
  if (!input.success) return res.status(400).json({ error: 'invalid_filter' });
  const { q, family, locale, kind, status, page } = input.data;
  const query = titleKey(q);
  const index = await adminEntries();
  const hits = query
    ? [...new Map([
      ...index.entries.filter((entry) => entry.searchCode === query.replaceAll(' ', '')),
      ...index.fuse.search(query).map(({ item }) => item),
    ].map((entry) => [entry.id, entry])).values()]
    : index.entries;
  const matches = hits.filter((entry) => (!family || entry.family === family) && (!locale || entry.locale === locale)
    && (!kind || Boolean(entry.isQuiz) === (kind === 'quiz')));
  const published = matches.filter((entry) => entry.published).length;
  const rows = status ? matches.filter((entry) => entry.published === (status === 'published')) : matches;
  const size = 25;
  res.json({
    total: rows.length,
    page,
    pageSize: size,
    rows: rows.slice((page - 1) * size, page * size),
    summary: { total: matches.length, published, draft: matches.length - published },
  });
});

admin.get('/entries/:id', async (req, res) => {
  const [[entry]] = await pool.execute(`SELECT ${fields} FROM tsd_entries WHERE id = ?`, [req.params.id]);
  if (!entry) return res.status(404).json({ error: 'entry_missing' });
  const [translations] = await pool.execute(
    'SELECT id, locale, title FROM tsd_entries WHERE article_key = ? AND id <> ? ORDER BY locale',
    [entry.articleKey, entry.id],
  );
  return res.json({ entry: publicEntry(entry), translations });
});

const editInput = z.object({
  title: z.string().trim().min(1).max(350),
  code: z.string().trim().max(40),
  family: z.enum(families),
  section: z.enum(sections),
  html: z.string().max(170_000),
  published: z.boolean(),
  editedAt: z.iso.datetime({ offset: true }).nullable(),
});

admin.patch('/entries/:id', async (req, res) => {
  const input = editInput.safeParse(req.body);
  if (!input.success) return res.status(400).json({ error: 'invalid_entry' });
  const edit = input.data;
  const html = cleanContent(edit.html);
  const text = searchableText(html);
  if (!text && !html.includes('<img ')) return res.status(400).json({ error: 'empty_entry' });
  const entry = await writeCatalog(async (client) => {
    const [updated] = await client.execute(
      `UPDATE tsd_entries SET title = ?, fault_code = ?, family = ?, section = ?, body_html = ?,
        search_text = ?, published = ?, edited_by = ?,
        edited_at = GREATEST(UTC_TIMESTAMP(3), COALESCE(edited_at + INTERVAL 1000 MICROSECOND, UTC_TIMESTAMP(3)))
        WHERE id = ? AND edited_at <=> ?`,
      [edit.title, edit.code, edit.family, edit.section, html, text, Number(edit.published), req.user.id,
        req.params.id, edit.editedAt ? new Date(edit.editedAt) : null],
    );
    if (!updated.affectedRows) return null;
    await client.query('UPDATE tsd_catalog SET revision = revision + 1 WHERE id = 1');
    const [[entry]] = await client.execute(`SELECT ${fields} FROM tsd_entries WHERE id = ?`, [req.params.id]);
    return publicEntry(entry);
  });
  if (!entry) return res.status(409).json({ error: 'entry_changed' });
  return res.json({ entry });
});
