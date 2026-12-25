import { conventionalBook, mcbGuide, trafficBook, topicEntries, validTopicBook } from './book-topics.js';
import express from 'express';
import { z } from 'zod';
import { requireSession } from './auth.js';
import { storeEntry, storeMedia, writeCatalog } from './catalog-writes.js';
import { cleanContent, mediaId, searchableText } from './content.js';
import { pool } from './db.js';

export const books = express.Router();
books.use(requireSession('admin'));
export const readerBooks = express.Router();
readerBooks.get('/wag5', requireSession(), (req, res) => sendBook('wag5', res));

const slug = z.string().regex(/^[a-z0-9][a-z0-9-]{0,79}$/);
const pageNumber = z.number().int().min(1).max(5000);
const title = z.string().trim().min(1).max(350);
const cell = z.string().max(12000);
const digest = z.string().regex(/^[a-f0-9]{64}$/);
const illustratedBooks = new Map([
  [conventionalBook.slug, conventionalBook],
  [mcbGuide.slug, mcbGuide],
  [trafficBook.slug, trafficBook],
  ['abb-locations', { prefix: 'abb-location-', source: 'ABB Data & Equipment Locations · ZRTI Bhusawal' }],
  ['underframe-checking', { prefix: 'underframe-checking-', source: 'Underframe Checking of Electric Locos' }],
  ['three-phase-quick-tips', { prefix: 'three-phase-quick-tips-', source: 'Quick Bits & Instructions for 3-Phase Locos', section: 'quick' }],
  ['three-phase-hindi-manual', { prefix: 'three-phase-hindi-manual-', source: 'Three Phase Hindi Manual · Central Railway', section: 'instructions' }],
]);
const block = z.discriminatedUnion('type', [
  z.object({ type: z.literal('text'), page: pageNumber, text: z.string().min(1).max(60000), textHi: z.string().trim().min(1).max(60000).optional(), role: z.enum(['heading','subheading','chapter','system','caption','message','lamp','effect','action']).optional() }),
  z.object({ type: z.literal('table'), page: pageNumber, rows: z.array(z.array(cell).min(1).max(40)).min(1).max(300) }),
  z.object({ type: z.literal('image'), page: pageNumber, mediaId: digest, alt: title, altHi: title.optional() }),
]);
const slice = z.object({
  title,
  titleHi: title.optional(),
  code: z.string().regex(/^F[0-9]{4}P[0-9]$/).optional(),
  keywords: z.string().trim().max(2500).optional(),
  page: pageNumber,
  depth: z.number().int().min(1).max(4),
  blocks: z.array(block).max(4000),
});
export const document = z.object({
  title: z.string().trim().min(1).max(150),
  sourceName: z.string().trim().min(1).max(255),
  format: z.literal('topics').optional(),
  sourceHash: digest,
  locale: z.enum(['en', 'hi']).optional(),
  pages: z.array(z.object({
    number: pageNumber,
    sourceMediaId: digest.optional(),
    printed: pageNumber.nullable(),
    figureOnly: z.boolean(),
    needsReview: z.boolean(),
  })).min(1).max(5000),
  chapters: z.array(z.object({
    number: z.number().int().min(0).max(500),
    title,
    titleHi: title.optional(),
    from: pageNumber,
    to: pageNumber,
    slices: z.array(slice).min(1).max(2000),
  })).min(1).max(500),
});

export function validCoverage(book, key) {
  if (!book.pages.every((page, index) => page.number === index + 1)) return false;
  const seen = new Set();
  for (const [index, chapter] of book.chapters.entries()) {
    const nextPage = index ? book.chapters[index - 1].to + 1 : 1;
    const shared = key === trafficBook.slug && index > 0 && chapter.from === nextPage - 1 &&
      [27, 39, 97, 185, 201].includes(chapter.from);
    if ((!shared && chapter.from !== nextPage) || chapter.to < chapter.from || chapter.to > book.pages.length) return false;
    if (index && chapter.number <= book.chapters[index - 1].number) return false;
    let previousPage = chapter.from;
    for (const section of chapter.slices) {
      if (section.page < previousPage || section.page > chapter.to) return false;
      seen.add(section.page);
      previousPage = section.page;
      for (const fragment of section.blocks) {
        if (fragment.page < previousPage || fragment.page > chapter.to) return false;
        seen.add(fragment.page);
        previousPage = fragment.page;
      }
    }
  }
  return book.chapters.at(-1).to === book.pages.length
    && book.pages.every((page) => page.figureOnly || seen.has(page.number));
}

books.get('/', async (req, res) => {
  const [rows] = await pool.query(
    `SELECT slug, title, source_name AS sourceName, page_count AS pageCount, updated_at AS updatedAt,
       CASE WHEN JSON_UNQUOTE(JSON_EXTRACT(document,'$.format'))='topics'
         THEN JSON_LENGTH(JSON_EXTRACT(document,'$.chapters[*].slices[*]')) END AS topicCount
     FROM book_slice_books ORDER BY title, slug`,
  );
  res.json({ books: rows });
});

async function sendBook(key, res) {
  const [[row]] = await pool.execute('SELECT document FROM book_slice_books WHERE slug = ?', [key]);
  if (!row) return res.status(404).json({ error: 'book_missing' });
  return res.json({ book: JSON.parse(row.document) });
}

books.get('/:slug', (req, res) => {
  if (!slug.safeParse(req.params.slug).success) return res.status(404).json({ error: 'book_missing' });
  return sendBook(req.params.slug, res);
});

// Images are immutable and survive application releases in the existing media table.
books.put('/media/:id', express.raw({ type: 'image/jpeg', limit: '1800kb' }), async (req, res) => {
  const media = req.body;
  if (!digest.safeParse(req.params.id).success || !Buffer.isBuffer(media)
      || media.length < 4 || media[0] !== 0xff || media[1] !== 0xd8
      || media.at(-2) !== 0xff || media.at(-1) !== 0xd9 || mediaId(media) !== req.params.id) {
    return res.status(400).json({ error: 'invalid_book_image' });
  }
  await storeMedia(pool, req.params.id, { type: 'image/jpeg', bytes: media });
  return res.sendStatus(204);
});

function plainHtml(text) {
  return text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
}

function illustratedEntries(book, { prefix, source, section: catalogSection }) {
  return book.chapters.flatMap((chapter) => chapter.slices.flatMap((section) => {
    const articleKey = prefix + String(section.page).padStart(3, '0');
    const image = section.blocks.find((item) => item.type === 'image');
    return ['en', 'hi'].map((locale) => {
      const hi = locale === 'hi';
      const title = hi ? section.titleHi : section.title;
      const pdfPage = hi ? 'मूल PDF पेज ' : 'Original PDF page ';
      const printed = book.pages[section.page - 1].printed;
      const pageLabel = pdfPage + section.page + (printed == null || printed === section.page
        ? '' : (hi ? ' · किताब का पेज ' : ' · Book page ') + printed);
      const html = cleanContent('<p>' + pageLabel + '</p>'
        + '<img src="media/' + image.mediaId + '" alt="' + plainHtml(title) + '">');
      return {
        id: articleKey + '-' + locale + '.html',
        articleKey, locale, family: 'three-phase', section: catalogSection ?? 'equipment', title, code: '',
        html,
        searchText: [section.title, section.titleHi, chapter.title, section.keywords, searchableText(html)].filter(Boolean).join(' '),
        source,
        sourceFile: book.sourceName,
        directoryGroup: catalogSection ? 'instructions' : 'locations',
        directoryOrder: section.page,
      };
    });
  }));
}

books.put('/:slug', express.json({ limit: '8mb' }), async (req, res) => {
  const key = slug.safeParse(req.params.slug);
  const input = document.safeParse(req.body);
  if (!key.success || !input.success || !validCoverage(input.data, key.data)) {
    return res.status(400).json({ error: 'invalid_book_slice' });
  }
  const book = input.data;
  const illustrated = illustratedBooks.get(key.data);
  const sections = book.chapters.flatMap((chapter) => chapter.slices);
  const images = [...new Set(sections.flatMap((section) =>
    section.blocks.filter((item) => item.type === 'image').map((item) => item.mediaId)))];
  const topics = book.format === 'topics';
  if ((!topics && [mcbGuide,trafficBook,conventionalBook].includes(illustrated)) || (topics && !validTopicBook(book, illustrated))) {
    return res.status(400).json({error:'invalid_topic_book'});
  }
  if (topics) images.push(...new Set(book.pages.map(page=>page.sourceMediaId).filter(id=>!images.includes(id))));
  if (illustrated && !topics && (sections.length !== book.pages.length
      || sections.some((section, i) => section.page !== i + 1 || !section.titleHi
        || section.blocks.length !== 1 || section.blocks[0].type !== 'image'
        || section.blocks[0].page !== section.page))) {
    return res.status(400).json({ error: 'invalid_location_pages' });
  }
  const generated = !illustrated ? [] : topics ? topicEntries(book, illustrated) : illustratedEntries(book, illustrated);
  const saved = await writeCatalog(async (client) => {
    if (illustrated?.section) {
      const [[existing]] = await client.execute(
        "SELECT source_hash, JSON_UNQUOTE(JSON_EXTRACT(document,'$.format')) AS kind FROM book_slice_books WHERE slug = ?",
        [key.data]);
      if (existing && ((!topics && existing.kind === 'topics') || (topics && existing.source_hash !== book.sourceHash))) {
        return 'source_conflict';
      }
    }
    if (images.length) {
      const [[result]] = await client.query('SELECT COUNT(*) AS count FROM tsd_media WHERE id IN (?)', [images]);
      if (Number(result.count) !== images.length) return false;
    }
    await client.execute(
      `INSERT INTO book_slice_books (slug, title, source_name, source_hash, page_count, document)
       VALUES (?, ?, ?, ?, ?, ?)
       ON DUPLICATE KEY UPDATE title = VALUES(title), source_name = VALUES(source_name),
         source_hash = VALUES(source_hash), page_count = VALUES(page_count),
         document = VALUES(document), updated_at = UTC_TIMESTAMP(3)`,
      [key.data, book.title, book.sourceName, book.sourceHash, book.pages.length, JSON.stringify(book)],
    );
    if (illustrated) {
      let changed = false;
      if (illustrated.section) {
        // Replace only unedited, generated index rows in this book. The archive,
        // original media and other books are untouched. Writes share one transaction.
        const [removed] = await client.query(
          'DELETE FROM tsd_entries WHERE edited_at IS NULL AND article_key REGEXP ? AND id NOT IN (?)',
          ['^'+illustrated.prefix+'([0-9]{3}|topic-[0-9]{2}-[0-9]{3})$',generated.map(e=>e.id)]
        );
        changed = removed.affectedRows > 0;
      }
      for (const entry of generated) changed = (await storeEntry(client, entry)) || changed;
      if (changed) await client.query('UPDATE tsd_catalog SET revision = revision + 1 WHERE id = 1');
    }
    return true;
  });
  if (saved === 'source_conflict') return res.status(409).json({error: saved});
  if (!saved) return res.status(400).json({ error: 'book_images_missing' });
  return res.json({ slug: key.data, pages: book.pages.length, chapters: book.chapters.length });
});
