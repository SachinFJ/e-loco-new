import test from 'node:test';
import assert from 'node:assert/strict';
import { conventionalBook, mcbGuide, trafficBook, topicEntries, validTopicBook } from '../src/book-topics.js';
const a = 'a'.repeat(64),
  b = 'b'.repeat(64),
  c = 'c'.repeat(64);
const spec = { prefix: 'three-phase-hindi-manual-', section: 'instructions' };
test('Conventional TSD keeps each symptom and circuit in its own searchable topic', () => {
  const starts = [1, 7, 10, 18, 40, 52, 65, 85, 95];
  const book = {
    sourceName: 'tsd best.pdf', locale: 'en',
    pages: Array(104).fill({sourceMediaId:a}),
    chapters: starts.map((from,i) => ({
      from, to: (starts[i+1] ?? 105)-1, number:i+1, title:'Relays',titleHi:'रिले',
      slices:['QLM','QOP'].map(title=>({
        title, titleHi:title+' रिले', page:from,
        blocks:[
          {type:'text',role:'heading',text:'Indication',page:from},
          {type:'text',text:title+' message',page:from},
          {type:'image',mediaId:b,alt:'Circuit',page:from},
          {type:'text',role:'chapter',text:'Grid label',page:from},
        ],
      })),
    })),
  };
  assert.ok(validTopicBook(book,conventionalBook));
  const rows=topicEntries(book,conventionalBook);
  assert.equal(new Set(rows.map(row=>row.id)).size,36);
  assert.ok(rows.every(row=>row.family==='conventional' && !row.directoryGroup && row.section==='reference'));
  assert.match(rows[1].searchText,/Grid label/);
  assert.match(rows[1].html,/QLM message.*img/);
  assert.doesNotMatch(rows[1].html,/Grid label|PDF|QOP/);
  book.chapters[0].slices[0].blocks=[];
  assert.equal(validTopicBook(book,conventionalBook),false);
});
test('Traffic is independent of locomotive directories and keeps table text searchable', () => {
  const book = {
    sourceName: 'traffic.pdf',
    pages: Array(203).fill({sourceMediaId:a}),
    chapters: Array.from({length:35}, (_,i) => ({
      number:i+1, title:'Signals', titleHi:'सिगनल', slices:[{
        title:'Signals', titleHi:'सिगनल', page:i+1,
        blocks:[
          {type:'text',text:'परिभाषा',page:i+1},
          {type:'image',mediaId:b,alt:'Table',page:i+1},
          {type:'text',role:'chapter',text:'Code in grid',page:i+1},
        ],
      }],
    })),
  };
  assert.equal(validTopicBook(book, trafficBook),true);
  const rows=topicEntries(book,trafficBook);
  assert.equal(new Set(rows.map(row=>row.id)).size,70);
  assert.ok(rows.every(row=>row.family==='traffic' && row.directoryGroup==='' && row.section==='reference'));
  assert.match(rows[0].searchText,/Code in grid/);
  assert.doesNotMatch(rows[0].html,/Code in grid|PDF/);
  assert.equal(rows[1].title,'सिगनल');
  book.chapters.pop();
  assert.equal(validTopicBook(book,trafficBook),false);
});
test('MCB guide keeps a single bilingual reading order with all seven illustrated sections', () => {
  const blocks = Array.from({ length: 7 }, (_, i) => i + 2).flatMap((page) => [
    { type: 'text', role: 'heading', page, text: 'Heading ' + page, textHi: 'शीर्षक ' + page },
    { type: 'text', page, text: '1. Point', textHi: '1. बिंदु' },
    { type: 'image', page, mediaId: c, alt: 'Knob', altHi: 'नॉब' },
  ]);
  const guide = {
    pages: Array(9).fill({sourceMediaId: a}),
    chapters: [{ number: 1, title: 'Guide', titleHi: 'गाइड',
      slices: [{ page: 1, title: 'MCB', titleHi: 'एमसीबी', blocks }] }],
  };
  assert.ok(validTopicBook(guide, mcbGuide));
  const [en, hi] = topicEntries(guide, mcbGuide);
  assert.equal(en.articleKey, 'three-phase-mcb-reset-topic-01-001');
  assert.match(en.html, /<h3>Heading 2<\/h3><p>1. Point<\/p><img/);
  assert.match(hi.html, /<h3>शीर्षक 2<\/h3><p>1. बिंदु<\/p><img/);
  assert.match(hi.html, /alt="नॉब"/);
  assert.doesNotMatch(hi.html, /Knob|Point|PDF/);
  assert.match(hi.searchText, /Knob/);
  assert.match(en.searchText, /नॉब/);
  assert.equal(hi.html.match(/<img/g).length, 7);
  blocks.pop();
  assert.ok(!validTopicBook(guide, mcbGuide));
  assert.ok(!validTopicBook(guide, spec));
});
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
test('Topics share pages without collisions and preserve both languages, figures and omit page links', () => {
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
  assert.doesNotMatch(en.html, /PDF|View original|<hr/);
  assert.doesNotMatch(hi.html, /मूल प्रति देखें/);
  assert.ok(en.html.includes('src="media/' + c + '"'));
});
test('Incomplete material, page scans alone and other book types are rejected', () => {
  assert.ok(!validTopicBook(book, spec));
  const full = {
    pages: Array(299).fill(book.pages[0]),
    chapters: Array.from({ length: 19 }, (_, number) => ({ ...book.chapters[0], number, slices: [topic] })),
  };
  assert.ok(validTopicBook(full, spec));
  assert.ok(!validTopicBook(full, {}));
  full.chapters[1].slices = [topic, topic];
  assert.ok(!validTopicBook(full, spec));
  full.chapters[1].slices = [{ ...topic, blocks: [topic.blocks[3]] }];
  assert.ok(!validTopicBook(full, spec));
});
test('Chapter heading, subheading and numbered items stay in a single searchable article', () => {
  const blocks = ['chapter', 'heading', 'subheading', undefined, undefined].map((role, i) => ({
    type: 'text',
    page: i === 4 ? 2 : 1,
    role,
    text: ['अध्याय 3', 'विशेषताएँ', 'प्रकार', '1. पहला', '2. दूसरा'][i],
  }));
  const rows = topicEntries(
    { ...book, chapters: [{ number: 3, title: 'Example', titleHi: 'उदाहरण', slices: [{ ...topic, blocks }] }] },
    spec,
  );
  assert.equal(rows.length, 2);
  assert.equal(rows[1].html, '<h3>विशेषताएँ</h3><h4>प्रकार</h4><p>1. पहला</p><p>2. दूसरा</p>');
  assert.match(rows[1].searchText, /अध्याय 3/);
  assert.match(rows[1].searchText, /दूसरा/);
});
