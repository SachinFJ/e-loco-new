import express from 'express';
import { z } from 'zod';
import { requireSession } from './auth.js';
import { pool } from './db.js';

export const books = express.Router();
books.use(requireSession('admin'));
export const readerBooks = express.Router();
readerBooks.get('/wag5', requireSession(), (req, res) => sendBook('wag5', res));

const slug = z.string().regex(/^[a-z0-9][a-z0-9-]{0,79}$/);
const pageNumber = z.number().int().min(1).max(5000);
const title = z.string().trim().min(1).max(350);
const cell = z.string().max(12000);
const block = z.discriminatedUnion('type', [
  z.object({ type: z.literal('text'), page: pageNumber, text: z.string().min(1).max(60000) }),
  z.object({ type: z.literal('table'), page: pageNumber, rows: z.array(z.array(cell).min(1).max(40)).min(1).max(300) }),
]);
const slice = z.object({
  title,
  page: pageNumber,
  depth: z.number().int().min(1).max(4),
  blocks: z.array(block).max(4000),
});
const document = z.object({
  title: z.string().trim().min(1).max(150),
  sourceName: z.string().trim().min(1).max(255),
  sourceHash: z.string().regex(/^[a-f0-9]{64}$/),
  pages: z.array(z.object({
    number: pageNumber,
    printed: pageNumber.nullable(),
    figureOnly: z.boolean(),
    needsReview: z.boolean(),
  })).min(1).max(5000),
  chapters: z.array(z.object({
    number: z.number().int().min(0).max(500),
    title,
    from: pageNumber,
    to: pageNumber,
    slices: z.array(slice).min(1).max(2000),
  })).min(1).max(500),
});

function validCoverage(book) {
  if (!book.pages.every((page, index) => page.number === index + 1)) return false;
  const seen = new Set();
  for (const [index, chapter] of book.chapters.entries()) {
    const nextPage = index ? book.chapters[index - 1].to + 1 : 1;
    if (chapter.from !== nextPage || chapter.to < chapter.from || chapter.to > book.pages.length) return false;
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
    `SELECT slug, title, source_name AS sourceName, page_count AS pageCount, updated_at AS updatedAt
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

books.put('/:slug', express.json({ limit: '8mb' }), async (req, res) => {
  const key = slug.safeParse(req.params.slug);
  const input = document.safeParse(req.body);
  if (!key.success || !input.success || !validCoverage(input.data)) {
    return res.status(400).json({ error: 'invalid_book_slice' });
  }
  const book = input.data;
  await pool.execute(
    `INSERT INTO book_slice_books (slug, title, source_name, source_hash, page_count, document)
     VALUES (?, ?, ?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE title = VALUES(title), source_name = VALUES(source_name),
       source_hash = VALUES(source_hash), page_count = VALUES(page_count),
       document = VALUES(document), updated_at = UTC_TIMESTAMP(3)`,
    [key.data, book.title, book.sourceName, book.sourceHash, book.pages.length, JSON.stringify(book)],
  );
  return res.json({ slug: key.data, pages: book.pages.length, chapters: book.chapters.length });
});
