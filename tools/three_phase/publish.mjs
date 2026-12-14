import { readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { createHash } from 'node:crypto';
import { isDeepStrictEqual } from 'node:util';
import { topicEntries } from '../../server/src/book-topics.js';
const root = resolve('data/book-slices');
const site = 'https://locotsd.shikshaksaathi.in/api';
const specs = [
  { slug: 'three-phase-quick-tips', count: 59, chapters: 7, topics: 64, section: 'quick' },
  { slug: 'three-phase-hindi-manual', count: 299, chapters: 19, topics: 204, section: 'instructions' },
];
const digest = (data) => createHash('sha256').update(data).digest('hex');
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const verifyOnly = !process.argv.includes('--publish');
async function request(path, options = {}, retry = true) {
  for (let attempt = 1; ; attempt++) {
    try {
      const response = await fetch(site + path, { ...options, signal: AbortSignal.timeout(45000) });
      if (!retry || attempt === 5 || ![429, 502, 503, 504].includes(response.status)) return response;
      await response.body?.cancel();
    } catch (err) {
      if (!retry || attempt === 5) throw err;
    }
    await wait(1500 * attempt);
  }
}
async function login(audience) {
  const response = await request(
    '/auth/login',
    {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        email: process.env.ABB_ADMIN_EMAIL,
        password: process.env.ABB_ADMIN_PASSWORD,
        audience,
      }),
    },
    false,
  );
  if (!response.ok) throw new Error(audience + ' login HTTP ' + response.status);
  return response;
}
async function parallel(items, fn, count = 6) {
  let index = 0;
  await Promise.all(
    Array.from({ length: count }, async () => {
      while (index < items.length) {
        const i = index++;
        await fn(items[i], i);
      }
    }),
  );
}
let cookie, authorization;
try {
  cookie = (await login('admin')).headers.getSetCookie()[0].split(';')[0];
  const admin = (path, options = {}) =>
    request('/admin' + path, { ...options, headers: { cookie, ...options.headers } });
  async function getBook(slug) {
    const response = await admin('/book-slices/' + slug);
    if (!response.ok) throw new Error(slug + ' read HTTP ' + response.status);
    return response.json();
  }
  const prior = new Map();
  for (const slug of ['wag5', 'abb-locations', 'underframe-checking']) {
    prior.set(slug, digest(JSON.stringify(await getBook(slug))));
  }
  for (const spec of specs) {
    const dir = join(root, spec.slug);
    const book = JSON.parse(await readFile(join(dir, 'book.json'), 'utf8'));
    const before = (await getBook(spec.slug)).book;
    const source = book.pages.map((page) => page.sourceMediaId);
    const previous =
      before.format === 'topics'
        ? before.pages.map((p) => p.sourceMediaId)
        : before.chapters.flatMap((c) => c.slices.map((s) => s.blocks[0].mediaId));
    if (
      !isDeepStrictEqual(previous, source) ||
      book.sourceHash !== before.sourceHash ||
      book.format !== 'topics' ||
      book.pages.length !== spec.count ||
      book.chapters.length !== spec.chapters
    )
      throw new Error('Originals do not match ' + spec.slug);
    const slices = book.chapters.flatMap((c) => c.slices);
    if (slices.length !== spec.topics) throw new Error('Incomplete topics');
    const ids = [
      ...new Set(slices.flatMap((s) => s.blocks.filter((b) => b.type === 'image').map((b) => b.mediaId))),
    ];
    spec.ids = [...new Set([...ids, ...source])];
    spec.entries = topicEntries(book, { prefix: spec.slug + '-', section: spec.section });
    console.log(spec.slug, source.length, 'original references match,', ids.length, 'illustrations');
    const changed = !isDeepStrictEqual(before, book);
    await parallel(
      ids,
      async (id) => {
        if (
          !verifyOnly &&
          changed &&
          !before.chapters.some((c) => c.slices.some((s) => s.blocks.some((b) => b.mediaId === id)))
        ) {
          const bytes = await readFile(join(dir, 'media', id + '.jpg'));
          if (digest(bytes) !== id) throw new Error('Invalid image');
          const result = await admin('/book-slices/media/' + id, {
            method: 'PUT',
            headers: { 'content-type': 'image/jpeg' },
            body: bytes,
          });
          if (result.status !== 204) throw new Error('Upload HTTP ' + result.status);
        }
        const img = await admin('/media/' + id);
        if (!img.ok || digest(Buffer.from(await img.arrayBuffer())) !== id)
          throw new Error('Invalid remote image ' + img.status);
      },
      4,
    );
    if (!verifyOnly && changed) {
      const response = await admin('/book-slices/' + spec.slug, {
        method: 'PUT',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(book),
      });
      if (!response.ok)
        throw new Error('Publication HTTP ' + response.status + ' ' + (await response.json()).error);
    }
    if (!isDeepStrictEqual((await getBook(spec.slug)).book, book)) throw new Error('Remote manifest mismatch');
    console.log(spec.slug, 'verified complete manifest, images and', slices.length, 'topics');
  }
  const appLogin = await login('app');
  authorization = 'Bearer ' + (await appLogin.json()).token;
  const snapshot = await request('/tsd/snapshot', { headers: { authorization } });
  if (!snapshot.ok) throw new Error('App snapshot HTTP ' + snapshot.status);
  const catalog = await snapshot.json();
  const media = new Set(catalog.media);
  for (const spec of specs) {
    const entries = new Map(
      catalog.entries.filter((e) => e.articleKey.startsWith(spec.slug + '-topic-')).map((e) => [e.id, e]),
    );
    if (!spec.ids.every((id) => media.has(id))) throw new Error('Missing media in snapshot');
    if (entries.size !== spec.entries.length) throw new Error('Unexpected entries for ' + spec.slug);
    for (const row of spec.entries) {
      const entry = entries.get(row.id);
      for (const field of ['code', 'title', 'html', 'directoryOrder', 'searchText', 'source']) {
        if (entry?.[field] !== row[field]) throw new Error('Catalog mismatch ' + row.id + ' ' + field);
      }
    }
    console.log(spec.slug, entries.size, 'app entries match, revision', catalog.revision);
  }
  for (const [slug, hash] of prior) {
    if (digest(JSON.stringify(await getBook(slug))) !== hash)
      throw new Error('Existing book was changed during import: ' + slug);
  }
  console.log('Existing ABB, Underframe and WAG5 manifests verified.');
} finally {
  if (authorization)
    await request('/auth/logout', { method: 'POST', headers: { authorization } }, false).catch(() => {});
  if (cookie) await request('/auth/admin/logout', { method: 'POST', headers: { cookie } }, false).catch(() => {});
}
