import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  Zap,
  ToggleRight,
  TrafficCone,
  TrainFront,
  CircuitBoard,
  MapPin,
  ClipboardCheck,
  ArrowLeft,
  BookOpen,
  ChevronLeft,
  ChevronRight,
  FileText,
  Search,
  X,
  ZoomIn,
} from 'lucide-react';
import './book-slices.css';

const covers = {
  'conventional-ac-tsd': CircuitBoard,
  'traffic-hindi-notes': TrafficCone,
  'three-phase-mcb-reset': ToggleRight,
  'three-phase-quick-tips': Zap,
  'three-phase-hindi-manual': BookOpen,
  'underframe-checking': ClipboardCheck,
  'abb-locations': MapPin,
  wag5: TrainFront,
};

function Cover({ slug }) {
  const Icon = covers[slug] ?? BookOpen;
  return (
    <span className="book-cover" data-book={slug}>
      <Icon size={26} aria-hidden="true" />
    </span>
  );
}

const path = '/admin/book-slices';

function numberRange(from, to) {
  return from === to ? String(from) : from + '–' + to;
}

export function BookSlices({ t, run, traffic = false }) {
  const [shelf, setShelf] = useState(null);
  const [selected, setSelected] = useState(traffic ? 'traffic-hindi-notes' : null);
  const [book, setBook] = useState(null);
  const [error, setError] = useState(false);

  useEffect(() => {
    const abort = new AbortController();
    setError(false);
    if (selected) setBook(null);
    run(selected ? path + '/' + encodeURIComponent(selected) : path, { signal: abort.signal })
      .then((data) => {
        if (abort.signal.aborted) return;
        if (selected) setBook(data.book);
        else setShelf(data.books);
      })
      .catch(() => {
        if (!abort.signal.aborted) setError(true);
      });
    return () => abort.abort();
  }, [run, selected]);

  function open(slug) {
    setBook(null);
    setSelected(slug);
    window.scrollTo({ top: 0 });
  }

  const conventionalSlugs = ['wag5', 'conventional-ac-tsd'];
  const groups = shelf?.some((item) => item.slug === 'conventional-ac-tsd')
    ? [
        [t('Conventional locomotives', 'कन्वेंशनल लोको'), shelf.filter((item) => conventionalSlugs.includes(item.slug))],
        [t('Other books', 'अन्य किताबें'), shelf.filter((item) => !conventionalSlugs.includes(item.slug))],
      ]
    : [['', shelf]];

  return (
    <>
      {selected && !traffic && (
        <button className="button back-button" type="button" onClick={() => open(null)}>
          <ArrowLeft size={17} />
          {t('Book Slice', 'पुस्तक संग्रह')}
        </button>
      )}
      {error ? (
        <p className="notice error" role="alert">
          {t('The book could not be loaded.', 'किताब लोड नहीं हो सकी।')}
        </p>
      ) : selected ? (
        book ? (
          <BookReader key={selected} slug={selected} book={book} t={t} />
        ) : (
          <p className="loading" role="status">
            {t('Loading book…', 'किताब लोड हो रही है…')}
          </p>
        )
      ) : (
        <section className="book-shelf" aria-labelledby="book-slice-heading">
          <header className="page-title shelf-banner">
            <div>
              <h1 id="book-slice-heading">{t('Book Slice', 'पुस्तक संग्रह')}</h1>
              {shelf && (
                <p>
                  {shelf.length} {t('books', 'किताबें')} ·{' '}
                  {shelf.reduce((sum, item) => sum + Number(item.pageCount), 0)} {t('PDF pages', 'PDF पेज')}
                </p>
              )}
            </div>
          </header>
          {shelf === null ? (
            <p className="loading" role="status">
              {t('Loading books…', 'किताबें लोड हो रही हैं…')}
            </p>
          ) : shelf.length ? (
            groups.map(([title, books]) => books.length > 0 && (
              <section key={title}>
                {title && <h2 className="shelf-group-title">{title}</h2>}
                <div className="book-grid">
                  {books.map((item) => (
                    <button
                      className="book-tile surface"
                      type="button"
                      key={item.slug}
                      onClick={() => open(item.slug)}
                    >
                      <Cover slug={item.slug} />
                      <span>
                        <strong>{item.title}</strong>
                        <small>
                          {item.topicCount
                            ? item.topicCount + ' ' + t('topics', 'विषय')
                            : item.pageCount + ' ' + t('PDF pages', 'PDF पेज')}
                        </small>
                      </span>
                      <ChevronRight size={20} className="book-tile-arrow" aria-hidden="true" />
                    </button>
                  ))}
                </div>
              </section>
            ))
          ) : (
            <p>{t('No books have been imported.', 'अभी कोई किताब इंपोर्ट नहीं हुई है।')}</p>
          )}
        </section>
      )}
    </>
  );
}

function BookReader({ slug, book, t }) {
  const topics = book.format === 'topics';
  const count = book.chapters.reduce((sum, c) => sum + c.slices.length, 0);
  const article = useRef(null);
  const active = useRef(null);
  const first = book.chapters.find((chapter) => chapter.number > 0) ?? book.chapters[0];
  const [chapterNumber, setChapterNumber] = useState(first.number);
  const [sliceIndex, setSliceIndex] = useState(0);
  const [query, setQuery] = useState('');
  const chapter = book.chapters.find((item) => item.number === chapterNumber);
  const current = chapter.slices[sliceIndex];
  const systems = useMemo(() => {
    const firstTopic = new Map();
    for (const [index, slice] of chapter.slices.entries()) {
      if (!slice.code) continue;
      const id = slice.code.slice(1, 3);
      if (!firstTopic.has(id)) firstTopic.set(id, index);
    }
    return firstTopic;
  }, [chapter]);
  const manual = slug === 'three-phase-hindi-manual' && topics;
  const guide = slug === 'three-phase-mcb-reset' && topics;
  const traffic = slug === 'traffic-hindi-notes';
  const conventional = slug === 'conventional-ac-tsd';
  const reading = guide || traffic || (manual && chapterNumber >= 1 && chapterNumber <= 16 && chapter.slices.length === 1);
  const headings = reading
    ? current.blocks.flatMap((block, index) => (block.role === 'heading' ? [{ block, index }] : []))
    : [];
  const ownPage = book.pages[current.page - 1];
  const pages = new Set([current.page, ...current.blocks.map((block) => block.page)]);
  const printedPage = (page) => book.pages[page - 1].printed;
  const chapterFigures = book.pages.slice(chapter.from - 1, chapter.to).filter((page) => page.figureOnly);
  const reviewPages = book.pages.filter((page) => page.needsReview);
  const chapterCount = book.chapters.filter((section) => section.number > 0).length;
  const children = [];
  for (let next = sliceIndex + 1; next < chapter.slices.length; next++) {
    const section = chapter.slices[next];
    if (section.depth <= current.depth) break;
    if (section.depth === current.depth + 1) children.push({ section, index: next });
  }

  const results = useMemo(() => {
    const search = query.trim().normalize('NFC').toLocaleLowerCase();
    if (!search) return null;
    const found = [];
    for (const group of book.chapters) {
      for (const [index, slice] of group.slices.entries()) {
        const parts = [
          slice.title,
          slice.titleHi,
          slice.keywords,
          slice.code,
          group.title,
          group.titleHi,
          ...slice.blocks.flatMap((block) =>
            block.type === 'text' ? [block.text, block.textHi] : block.type === 'image' ? [block.alt, block.altHi] : block.rows.flat(),
          ),
        ];
        const normalized = parts.filter(Boolean).join(' ').normalize('NFC').toLocaleLowerCase();
        if (search.split(/\s+/).every((term) => normalized.includes(term))) {
          found.push({ group, index, slice });
        }
      }
    }
    return found;
  }, [book, query]);

  function select(number, index = 0) {
    setChapterNumber(number);
    setSliceIndex(index);
    setQuery('');
    requestAnimationFrame(() => {
      const link = active.current;
      if (link) link.parentElement.scrollTop = link.offsetTop - link.parentElement.clientHeight / 2;
      const search = query.trim().normalize('NFC').toLocaleLowerCase();
      const match =
        manual &&
        search &&
        Array.from(article.current?.querySelectorAll('.book-text,h3,h4,td') ?? []).find((el) =>
          el.textContent.normalize('NFC').toLocaleLowerCase().includes(search),
        );
      (match || article.current)?.scrollIntoView({ block: match ? 'center' : 'start' });
      if (match)
        match.animate([{ backgroundColor: '#fff0a6' }, { backgroundColor: 'transparent' }], { duration: 3200 });
    });
  }
  const sliceTitle = (slice) => t(slice.title, slice.titleHi || slice.title);
  const chapterTitle = (group) => t(group.title, group.titleHi || group.title);
  const chapterIndex = book.chapters.indexOf(chapter);
  const previous = sliceIndex
    ? [chapter.number, sliceIndex - 1]
    : chapterIndex > 0
      ? [book.chapters[chapterIndex - 1].number, book.chapters[chapterIndex - 1].slices.length - 1]
      : null;
  const next =
    sliceIndex + 1 < chapter.slices.length
      ? [chapter.number, sliceIndex + 1]
      : chapterIndex + 1 < book.chapters.length
        ? [book.chapters[chapterIndex + 1].number, 0]
        : null;

  return (
    <section className={topics ? 'book-reader topic-reader' : 'book-reader'}>
      <header className="book-header surface">
        <Cover slug={slug} />
        <div>
          <h1>{book.title}</h1>
          <p>
            {traffic ? t('34 chapters · Abbreviations · Hindi training notes (2012)', '34 अध्याय · संक्षिप्त शब्द · हिंदी प्रशिक्षण नोट्स (2012)') : manual ? (
              t('16 chapters · Fault directory', '16 अध्याय · दोष निवारण निर्देशिका')
            ) : (
              <>
                {chapterCount} {t('chapters', 'अध्याय')} ·{' '}
                {topics ? count + ' ' + t('topics', 'विषय') : book.pages.length + ' ' + t('PDF pages', 'PDF पेज')}
              </>
            )}
          </p>
        </div>
        <span className="book-source">{conventional ? 'ELTC · Uslapur' : book.sourceName}</span>
      </header>
      {reviewPages.length > 0 && (
        <p className="book-review" role="status">
          {t('Source comparison pending on PDF pages', 'इन PDF पेजों की मूल प्रति से जाँच बाकी है')}{' '}
          {reviewPages.map((page) => page.number).join(', ')}
        </p>
      )}
      <div className="book-workspace">
        <aside className="book-index surface" aria-label={t('Book navigation', 'किताब नेविगेशन')}>
          <div className="book-index-search">
            <Search size={17} aria-hidden="true" />
            <input
              type="search"
              value={query}
              maxLength={100}
              aria-label={t('Search this book', 'किताब में खोजें')}
              placeholder={t('Search this book', 'किताब में खोजें')}
              onChange={(event) => setQuery(event.target.value)}
            />
          </div>
          {results ? (
            <div className="book-results">
              {results.length ? (
                <p className="book-result-count">
                  {t('Matching sections', 'मिलते सेक्शन')} ({results.length})
                </p>
              ) : (
                <p className="book-result-count">{t('No matching sections', 'कोई सेक्शन नहीं मिला')}</p>
              )}
              {results.map(({ group, index, slice }) => (
                <button
                  type="button"
                  className="slice-link"
                  key={group.number + '-' + index}
                  onClick={() => select(group.number, index)}
                >
                  <span>{sliceTitle(slice)}</span>
                  <small>{topics ? t('Ch. ', 'अ. ') + group.number : 'PDF ' + slice.page}</small>
                </button>
              ))}
            </div>
          ) : (
            <>
              <label className="book-chapter-label">
                {t('Chapter', 'अध्याय')}
                <select
                  aria-label={t('Chapter', 'अध्याय')}
                  value={chapterNumber}
                  onChange={(event) => select(Number(event.target.value))}
                >
                  {book.chapters.map((item) => (
                    <option key={item.number} value={item.number}>
                      {traffic && item.number === 35 ? t('Appendix · ', 'परिशिष्ट · ') : item.number ? item.number + '. ' : ''}
                      {chapterTitle(item)}
                    </option>
                  ))}
                </select>
              </label>
              {systems.size > 1 && (
                <label className="book-chapter-label subsystem-jump">
                  {t('Jump to subsystem', 'सब-सिस्टम पर जाएँ')}
                  <select
                    value={current.code?.slice(1, 3) ?? ''}
                    onChange={(event) => select(chapterNumber, systems.get(event.target.value))}
                  >
                    <option value="" disabled>
                      {t('Choose a subsystem', 'सब-सिस्टम चुनें')}
                    </option>
                    {[...systems].map(([id, index]) => (
                      <option key={id} value={id}>
                        SS {id} · {chapter.slices[index].code}
                      </option>
                    ))}
                  </select>
                </label>
              )}
              <nav aria-label={t('Chapter sections', 'अध्याय के सेक्शन')} className="book-slice-list">
                {reading && headings.length > 0
                  ? headings.map(({ block, index }) => (
                      <button
                        className="slice-link"
                        type="button"
                        key={index}
                        onClick={() =>
                          article.current
                            ?.querySelector('[data-heading="' + index + '"]')
                            ?.scrollIntoView({ block: 'start' })
                        }
                      >
                        {t(block.text, block.textHi || block.text).replace(/\s+-$/, '')}
                      </button>
                    ))
                  : chapter.slices.map((slice, index) => (
                      <button
                        type="button"
                        key={index}
                        className={'slice-link depth-' + slice.depth}
                        ref={index === sliceIndex ? active : null}
                        aria-current={index === sliceIndex ? 'page' : undefined}
                        onClick={() => select(chapterNumber, index)}
                      >
                        <span>{sliceTitle(slice)}</span>
                        <small>{topics ? index + 1 : (printedPage(slice.page) ?? 'PDF ' + slice.page)}</small>
                      </button>
                    ))}
              </nav>
            </>
          )}
        </aside>
        <article ref={article} className="book-article surface" lang={guide ? t('en', 'hi') : book.locale || 'hi'}>
          <header className="book-article-head">
            <span className="book-chapter-name">
              {traffic && chapter.number === 35 ? t('Appendix', 'परिशिष्ट') : chapter.number ? t('Chapter ', 'अध्याय ') + chapter.number + (reading ? '' : ' · ') : ''}
              {!reading && chapterTitle(chapter)}
            </span>
            <h2>
              {current.code && <span className="reader-code">{current.code}</span>}
              {current.code ? sliceTitle(current).replace(current.code + ' · ', '') : sliceTitle(current)}
            </h2>
            {traffic && <p>{t('Hindi training notes from 2012. Check current rules before use.', '2012 के प्रशिक्षण नोट्स। उपयोग से पहले वर्तमान नियम जाँचें।')}</p>}
            {conventional && <p>{t('Training reference · Check current instructions before use.', 'प्रशिक्षण संदर्भ · उपयोग से पहले वर्तमान निर्देश जाँचें।')}</p>}
            {topics && !reading && (
              <p>
                {t('Topic', 'विषय')} {sliceIndex + 1} / {chapter.slices.length} ·{' '}
                {book.locale === 'en'
                  ? t('English original', 'मूल पाठ अंग्रेज़ी में है')
                  : t('Hindi original', 'मूल पाठ हिंदी में है')}
              </p>
            )}
            {!topics && pages.size > 1 && (
              <p>
                {t('PDF pages', 'PDF पेज')} {numberRange(ownPage.number, Math.max(...pages))}
              </p>
            )}
          </header>
          {current.blocks.length === 0 && ownPage.figureOnly && (
            <p className="book-figure-note">
              <FileText size={18} />
              {t('This source section is a figure.', 'मूल किताब में यह सेक्शन एक चित्र है।')}
            </p>
          )}
          {current.blocks.map((original, index) => {
            const block = original.textHi
              ? { ...original, text: t(original.text, original.textHi) }
              : original.altHi ? { ...original, alt: t(original.alt, original.altHi) } : original;
            if (block.role === 'chapter') return null;
            if (
              block.role === 'heading' &&
              current.blocks.length > 1 &&
              block.text.replace(/[ :-]+$/, '') === sliceTitle(current)
            )
              return null;
            const newPage = index === 0 || current.blocks[index - 1].page !== block.page;
            return (
              <React.Fragment key={index}>
                {!topics && newPage && (
                  <div className="book-page-label">
                    {t('PDF page', 'PDF पेज')} {block.page}
                    {printedPage(block.page) != null &&
                      ' · ' + t('Book page ', 'किताब का पेज ') + printedPage(block.page)}
                  </div>
                )}
                {block.type === 'text' ? (
                  <BookText
                    block={block}
                    index={index}
                    reading={reading || conventional}
                    t={t}
                    continuation={index > 0 && current.blocks[index - 1].role === block.role}
                  />
                ) : block.type === 'image' ? (
                  <BookImage key={block.mediaId} block={block} t={t} />
                ) : (
                  <div className="book-table-scroll">
                    <table className="book-table">
                      <tbody>
                        {block.rows.map((row, rowIndex) => (
                          <tr key={rowIndex}>
                            {row.map((cell, cellIndex) => (
                              <td key={cellIndex}>{cell}</td>
                            ))}
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </React.Fragment>
            );
          })}
          {topics && !manual && !guide && !traffic && (
            <SourcePages key={chapterNumber + '-' + sliceIndex} pages={pages} book={book} t={t} />
          )}
          {children.length > 0 && (
            <div className="book-child-sections">
              <h3>{t('Subsections', 'उप-सेक्शन')}</h3>
              {children.map(({ section, index }) => (
                <button
                  type="button"
                  className="slice-link"
                  key={index}
                  onClick={() => select(chapterNumber, index)}
                >
                  <span>{sliceTitle(section)}</span>
                  <ChevronRight size={15} aria-hidden="true" />
                </button>
              ))}
            </div>
          )}
          {chapterFigures.length > 0 && (
            <p className="book-figure-note">
              {t('Figure-only PDF pages in this chapter', 'इस अध्याय में केवल चित्र वाले PDF पेज')}{' '}
              {chapterFigures.map((page) => page.number).join(', ')}
            </p>
          )}
          <div className="book-pagination">
            <button
              type="button"
              className="button secondary"
              disabled={!previous}
              onClick={() => select(...previous)}
            >
              <ChevronLeft size={17} />
              {reading ? t('Previous chapter', 'पिछला अध्याय') : t('Previous section', 'पिछला सेक्शन')}
            </button>
            <button type="button" className="button secondary" disabled={!next} onClick={() => select(...next)}>
              {reading ? t('Next chapter', 'अगला अध्याय') : t('Next section', 'अगला सेक्शन')}
              <ChevronRight size={17} />
            </button>
          </div>
        </article>
      </div>
    </section>
  );
}

function SourcePages({ pages, book, t }) {
  const [open, setOpen] = useState(false);
  return (
    <details className="reader-original" onToggle={(event) => setOpen(event.currentTarget.open)}>
      <summary>
        {t('View original', 'मूल प्रति देखें')} · PDF {numberRange(Math.min(...pages), Math.max(...pages))}
      </summary>
      {open &&
        Array.from(pages, (n) => (
          <BookImage key={n} block={{ mediaId: book.pages[n - 1].sourceMediaId, alt: 'PDF ' + n }} t={t} />
        ))}
    </details>
  );
}

function BookText({ block, t, continuation, index, reading }) {
  const role = block.role;
  if (role === 'heading') return <h3 data-heading={index}>{block.text.replace(/\s+-$/, '')}</h3>;
  if (role === 'subheading') return <h4>{block.text.replace(/\s+-$/, '')}</h4>;
  const point = reading && block.text.match(/^(\d{1,3}[.)]|•)\s+(.+)$/s);
  if (point)
    return (
      <div className="book-text printed-point">
        <strong>{point[1]}</strong>
        <span>{point[2]}</span>
      </div>
    );
  const label = {
    message: t('Fault message', 'फ़ॉल्ट संदेश'),
    lamp: t('Indications', 'संकेतक बत्तियाँ'),
    effect: t('Effect', 'प्रभाव'),
    action: t('Loco pilot action', 'लोको पायलट की कार्यवाही'),
  }[role];
  return (
    <>
      {label && !continuation && <h3>{label}</h3>}
      <div className="book-text" data-role={role}>
        {block.text}
      </div>
    </>
  );
}

function BookImage({ block, t }) {
  const dialog = useRef(null);
  const [zoom, setZoom] = useState(1);
  const [loaded, setLoaded] = useState(false);
  const [failed, setFailed] = useState(false);
  const src = '/api/admin/media/' + block.mediaId;
  return (
    <figure className="book-image">
      <button
        className="book-image-preview"
        type="button"
        disabled={!loaded || failed}
        onClick={() => {
          setZoom(1);
          dialog.current.showModal();
        }}
      >
        <img
          src={src}
          alt={block.alt}
          loading="lazy"
          onLoad={() => setLoaded(true)}
          onError={() => setFailed(true)}
        />
        {!loaded && !failed && (
          <span className="loading" role="status">
            {t('Loading image…', 'चित्र लोड हो रहा है…')}
          </span>
        )}
        {loaded && (
          <span className="zoom-label">
            <ZoomIn size={16} />
            {t('Zoom diagram', 'चित्र बड़ा करें')}
          </span>
        )}
      </button>
      {failed && (
        <span className="notice error" role="alert">
          {t('Image unavailable', 'चित्र उपलब्ध नहीं है')}
        </span>
      )}
      <dialog className="book-image-dialog" ref={dialog} aria-label={block.alt}>
        <div className="book-image-tools">
          <label>
            {t('Zoom', 'ज़ूम')} {Math.round(zoom * 100)}%{' '}
            <input
              type="range"
              min="1"
              max="4"
              step=".25"
              value={zoom}
              onChange={(event) => setZoom(Number(event.target.value))}
            />
          </label>
          <button className="button secondary" type="button" onClick={() => dialog.current.close()}>
            <X size={16} />
            {t('Close', 'बंद करें')}
          </button>
        </div>
        <div className="book-image-pan">
          <img src={src} alt={block.alt} style={{ width: zoom * 100 + '%' }} />
        </div>
      </dialog>
    </figure>
  );
}
