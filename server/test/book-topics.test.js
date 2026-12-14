import test from 'node:test';
import assert from 'node:assert/strict';
import { topicEntries, validTopicBook } from '../src/book-topics.js';
const a = 'a'.repeat(64),
  b = 'b'.repeat(64),
  c = 'c'.repeat(64);
const spec = { prefix: 'three-phase-hindi-manual-', section: 'instructions' };
const topic = {
  page: 1,
  title: 'Contact',
  titleHi: 'संपर्क',
  code: 'F0101P1',
  blocks: [
    { type: 'text', text: 'A <script> B', role: 'message', page: 1 },
    { type: 'text', text: 'मूल पाठ', role: 'action', page: 1 },
    { type: 'text', text: 'More', role: 'action', page: 2 },
    { type: 'image', alt: 'Drawing', mediaId: c, page: 2 },
    { type: 'table', rows: [['x', 'y & z']], page: 2 },
  ],
};
const book = {
  sourceName: 'sample.pdf',
  pages: [{ sourceMediaId: a }, { sourceMediaId: b }],
  chapters: [{ number: 17, title: 'Directory', titleHi: 'निर्देशिका', slices: [topic, { ...topic, page: 2 }] }],
};
test('Topics share pages without collisions and preserve both languages, figures and originals', () => {
  const rows = topicEntries(book, spec);
  assert.equal(new Set(rows.map((e) => e.id)).size, 4);
  const [en, hi] = rows;
  assert.equal(en.articleKey, hi.articleKey);
  assert.equal(en.code, 'F0101P1');
  assert.equal(hi.source, 'निर्देशिका');
  assert.equal(hi.title, topic.titleHi);
  assert.match(en.searchText, /मूल पाठ/);
  assert.equal(en.html.split('Loco pilot action').length, 2);
  assert.match(en.html, /<td>y &amp; z/);
  assert.ok(!en.html.includes('<script>'));
  for (const id of [a, b]) assert.ok(en.html.includes('href="media/' + id + '"'));
  assert.ok(en.html.includes('src="media/' + c + '"'));
});
test('Incomplete material, page scans alone and other book types are rejected', () => {
  assert.ok(!validTopicBook(book, spec));
  const full = {
    pages: Array(299).fill(book.pages[0]),
    chapters: Array.from({ length: 19 }, (_, number) => ({ ...book.chapters[0], number })),
  };
  assert.ok(validTopicBook(full, spec));
  assert.ok(!validTopicBook(full, {}));
  full.chapters[1].slices = [{ ...topic, blocks: [topic.blocks[3]] }];
  assert.ok(!validTopicBook(full, spec));
});
