import { cleanContent, searchableText } from './content.js';

export const conventionalBook = {
  slug: 'conventional-ac-tsd',
  prefix: 'conventional-ac-tsd-',
  family: 'conventional',
  section: 'reference',
};

export const trafficBook = {
  slug: 'traffic-hindi-notes',
  prefix: 'traffic-hindi-notes-',
  family: 'traffic',
  section: 'reference',
};

export const mcbGuide = {
  slug: 'three-phase-mcb-reset',
  prefix: 'three-phase-mcb-reset-',
  section: 'instructions',
};

const labels = {
  message: ['Fault message', 'फ़ॉल्ट संदेश'],
  lamp: ['Indications', 'संकेतक बत्तियाँ'],
  effect: ['Effect', 'प्रभाव'],
  action: ['Loco pilot action', 'लोको पायलट की कार्यवाही'],
};

const escape = (s) =>
  s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

function render(block, locale, previous) {
  if (block.type === 'image') {
    const alt = locale === 'hi' ? block.altHi ?? block.alt : block.alt;
    return '<img src="media/' + block.mediaId + '" alt="' + escape(alt) + '">';
  }
  if (block.type === 'table') {
    return (
      '<table>' +
      block.rows
        .map((row) => '<tr>' + row.map((cell) => '<td>' + escape(cell) + '</td>').join('') + '</tr>')
        .join('') +
      '</table>'
    );
  }
  const value = escape(locale === 'hi' ? block.textHi ?? block.text : block.text);
  if (block.role === 'chapter') return '';
  if (block.role === 'heading' || block.role === 'subheading') {
    const tag = block.role === 'heading' ? 'h3' : 'h4';
    return '<' + tag + '>' + value.replace(/\s+[-:]$/, '') + '</' + tag + '>';
  }
  if (block.role === 'system') return '<blockquote>' + value + '</blockquote>';
  if (block.role === 'caption') return '<p><i>' + value + '</i></p>';
  const label = block.role !== previous?.role && labels[block.role]?.[locale === 'hi' ? 1 : 0];
  const body = value
    .split('\n')
    .map((line) => '<p>' + line + '</p>')
    .join('');
  return (label ? '<h3>' + label + '</h3>' : '') + body;
}

export function validTopicBook(book, spec) {
  if (!spec?.section || !book.pages.every((page) => page.sourceMediaId)) return false;
  if (spec.prefix === conventionalBook.prefix) {
    const starts = [1, 7, 10, 18, 40, 52, 65, 85, 95];
    return book.locale === 'en' && book.pages.length === 104 &&
      book.chapters.length === starts.length &&
      book.chapters.every((chapter, i) =>
        chapter.number === i + 1 && chapter.from === starts[i] &&
        chapter.to === (starts[i+1] ?? 105) - 1 && chapter.titleHi &&
        chapter.slices.length > 0 && chapter.slices.every(topic =>
          topic.titleHi && topic.blocks.some(b => b.role !== 'chapter')));
  }
  if (spec.prefix === trafficBook.prefix) {
    return book.pages.length === 203 && book.chapters.length === 35 &&
      book.chapters.every((chapter,i) => chapter.number === i+1 && chapter.titleHi &&
        chapter.slices.length === 1 && chapter.slices[0].titleHi &&
        chapter.slices[0].blocks.some(b => b.type === 'text' && !b.role));
  }
  if (spec.prefix === mcbGuide.prefix) {
    const [chapter] = book.chapters;
    const topic = chapter?.slices[0];
    if (book.pages.length !== 9 || book.chapters.length !== 1 || chapter.number !== 1 ||
        chapter.slices.length !== 1 || !chapter.titleHi || !topic.titleHi) return false;
    const blocks = topic.blocks;
    return blocks.every((b) => b.type === 'image' ? b.altHi : b.type === 'text' && b.textHi && b.text.trim()) &&
      [2, 3, 4, 5, 6, 7, 8].every((page) =>
        blocks.some((b) => b.page === page && b.role === 'heading') &&
        blocks.some((b) => b.page === page && b.type === 'text' && (!b.role || b.role === 'subheading')) &&
        blocks.some((b) => b.page === page && b.type === 'image'));
  }
  const expected = spec.section === 'quick' ? [59, 7, 1] : [299, 19, 0];
  return (
    book.pages.length === expected[0] &&
    book.chapters.length === expected[1] &&
    book.chapters.every(
      (chapter, index) =>
        chapter.number === expected[2] + index &&
        chapter.titleHi &&
        (spec.section !== 'instructions' ||
          index === 0 ||
          index > 16 ||
          (chapter.slices.length === 1 &&
            chapter.slices[0].blocks.some((b) => b.role !== 'chapter' && b.type !== 'image'))) &&
        chapter.slices.every((s) => s.titleHi && s.blocks.length && s.blocks.some((b) => b.type !== 'image')),
    )
  );
}

export function topicEntries(book, spec) {
  return book.chapters.flatMap((chapter) =>
    chapter.slices.flatMap((topic, index) => {
      const key =
        spec.prefix +
        'topic-' +
        String(chapter.number).padStart(2, '0') +
        '-' +
        String(index + 1).padStart(3, '0');
      const pages = [...new Set([topic.page, ...topic.blocks.map((b) => b.page)])];
      return ['en', 'hi'].map((locale) => {
        const hi = locale === 'hi';
        const title = hi ? topic.titleHi : topic.title;
        const chapterName = hi ? chapter.titleHi : chapter.title;
        const fragments = topic.blocks.filter(
          (b) => !(b.role === 'heading' && (hi ? b.textHi ?? b.text : b.text).replace(/[ :-]+$/, '') === title),
        );
        const content = (fragments.length ? fragments : topic.blocks)
          .map((b, i, blocks) => render(b, locale, blocks[i - 1]))
          .join('');
        const references = pages.map((n) => {
          const page = book.pages[n - 1];
          return (
            '<a href="media/' +
            page.sourceMediaId +
            '">PDF ' +
            n +
            (page.printed ? ' · ' + (hi ? 'पृष्ठ ' : 'p. ') + page.printed : '') +
            '</a>'
          );
        });
        const html = cleanContent(
          spec.section === 'instructions' || spec.section === 'reference'
            ? content
            : content +
                '<hr><h4>' +
                (hi ? 'मूल प्रति देखें' : 'View original') +
                '</h4><p>' +
                references.join('　') +
                '</p>',
        );
        return {
          id: key + '-' + locale + '.html',
          articleKey: key,
          locale,
          family: spec.family ?? 'three-phase',
          section: spec.section,
          title,
          code: topic.code ?? '',
          html,
          source: chapterName,
          sourceFile: book.sourceName,
          directoryGroup: spec.section === 'reference' ? '' : 'instructions',
          directoryOrder: spec.section === 'reference' ? 0 : topic.page,
          searchText: [
            topic.title,
            topic.titleHi,
            chapter.title,
            chapter.titleHi,
            topic.keywords,
            ...topic.blocks.filter((b) => b.textHi || b.altHi)
              .map((b) => hi ? b.text || b.alt : b.textHi || b.altHi),
            ...topic.blocks.filter((b) => b.role === 'chapter').map((b) => b.text),
            searchableText(html),
          ]
            .filter(Boolean)
            .join(' '),
        };
      });
    }),
  );
}
