import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

import 'content_reader.dart';
import 'design.dart';
import 'state.dart';
import 'wag5.dart';

class Wag5BookScreen extends StatefulWidget {
  const Wag5BookScreen({super.key, required this.state});
  final AppState state;

  @override
  State<Wag5BookScreen> createState() => _Wag5BookScreenState();
}

class _Wag5BookScreenState extends State<Wag5BookScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  String _term = '';
  (Wag5Book, String)? _pending;
  Future<List<BookSlice>>? _results;
  AppState get state => widget.state;

  void _setTerm(String value) {
    _debounce?.cancel();
    setState(() => _term = value.trim());
  }

  static List<BookSlice> _find((Wag5Book, String) query) =>
      query.$1.find(query.$2);

  Future<List<BookSlice>> _search(Wag5Book book) {
    final request = (book, _term);
    if (request != _pending) {
      _pending = request;
      _results = compute(_find, request);
    }
    return _results!;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      final book = state.wag5;
      return Scaffold(
        appBar: handbookAppBar(title: Text(book?.title ?? 'WAG5 Book')),
        body: ReaderBody(
          child: book == null
              ? _BookDownload(state: state)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: TextField(
                        controller: _query,
                        autocorrect: false,
                        onChanged: (value) {
                          _debounce?.cancel();
                          _debounce = Timer(
                            const Duration(milliseconds: 180),
                            () => _setTerm(value),
                          );
                        },
                        onSubmitted: _setTerm,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: state.label(
                            'Search WAG5 Book',
                            'WAG5 किताब में खोजें',
                          ),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.text.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: state.label(
                                    'Clear search',
                                    'खोज साफ़ करें',
                                  ),
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    _query.clear();
                                    _setTerm('');
                                  },
                                ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _term.isEmpty
                          ? RefreshIndicator(
                              onRefresh: state.refresh,
                              child: _ChapterList(state: state, book: book),
                            )
                          : FutureBuilder<List<BookSlice>>(
                              future: _search(book),
                              builder: (context, snapshot) {
                                if (snapshot.connectionState !=
                                    ConnectionState.done) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                final matches = snapshot.data ?? const [];
                                if (matches.isEmpty) {
                                  return Center(
                                    child: Text(
                                      state.label(
                                        'No matching sections',
                                        'कोई मिलता-जुलता सेक्शन नहीं मिला',
                                      ),
                                    ),
                                  );
                                }
                                return ListView.separated(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    8,
                                    20,
                                    20,
                                  ),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  itemCount: matches.length + 1,
                                  separatorBuilder: (_, _) =>
                                      const Divider(height: 1),
                                  itemBuilder: (context, index) => index == 0
                                      ? Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            0,
                                            4,
                                            0,
                                            12,
                                          ),
                                          child: Text(
                                            state.label(
                                              'Results (${matches.length})',
                                              'नतीजे (${matches.length})',
                                            ),
                                            style: Theme.of(
                                              context,
                                            ).textTheme.labelLarge,
                                          ),
                                        )
                                      : Wag5ResultTile(
                                          state: state,
                                          book: book,
                                          slice: matches[index - 1],
                                        ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
        ),
      );
    },
  );
}

class _BookDownload extends StatelessWidget {
  const _BookDownload({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.syncingWag5)
            const CircularProgressIndicator()
          else
            const Icon(Icons.cloud_download_outlined, size: 34),
          const SizedBox(height: 12),
          Text(
            state.syncingWag5
                ? state.label(
                    'Downloading WAG5 Book…',
                    'WAG5 किताब डाउनलोड हो रही है…',
                  )
                : state.wag5DownloadFailed
                ? state.label(
                    'The book could not be downloaded.',
                    'किताब डाउनलोड नहीं हो सकी।',
                  )
                : state.label(
                    'Download WAG5 Book to read it offline.',
                    'ऑफ़लाइन पढ़ने के लिए WAG5 किताब डाउनलोड करें।',
                  ),
            textAlign: TextAlign.center,
          ),
          if (!state.syncingWag5) ...[
            const SizedBox(height: 10),
            FilledButton(
              onPressed: state.refresh,
              child: Text(
                state.wag5DownloadFailed
                    ? state.label('Retry', 'फिर कोशिश करें')
                    : state.label('Download', 'डाउनलोड करें'),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _ChapterList extends StatelessWidget {
  const _ChapterList({required this.state, required this.book});
  final AppState state;
  final Wag5Book book;

  @override
  Widget build(BuildContext context) {
    final chapters = book.chapters
        .where((chapter) => chapter.number > 0)
        .length;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: book.chapters.length + 1,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _BookHeading(
              label: state.label('Conventional', 'कन्वेंशनल'),
              title: state.label('Table of contents', 'विषय सूची'),
              detail: state.label(
                '$chapters chapters · ${book.pages.length} PDF pages · Hindi source',
                '$chapters अध्याय · ${book.pages.length} PDF पेज · हिंदी मूल',
              ),
            ),
          );
        }
        final chapter = book.chapters[index - 1];
        return _BookRow(
          icon: Icons.menu_book_outlined,
          title: chapter.number == 0
              ? chapter.title
              : '${chapter.number}. ${chapter.title}',
          detail: state.label(
            'PDF pages ${chapter.from}–${chapter.to}',
            'PDF पेज ${chapter.from}–${chapter.to}',
          ),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  _ChapterScreen(state: state, book: book, chapter: chapter),
            ),
          ),
        );
      },
    );
  }
}

class _ChapterScreen extends StatelessWidget {
  const _ChapterScreen({
    required this.state,
    required this.book,
    required this.chapter,
  });
  final AppState state;
  final Wag5Book book;
  final BookChapter chapter;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: handbookAppBar(title: Text(book.title)),
    body: ReaderBody(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        itemCount: chapter.slices.length + 1,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index == 0) {
            final figures = book.pages
                .skip(chapter.from - 1)
                .take(chapter.to - chapter.from + 1)
                .where((page) => page.figureOnly)
                .map((page) => page.pdf)
                .join(', ');
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _BookHeading(
                label: chapter.number == 0
                    ? state.label('Contents', 'विषय सूची')
                    : state.label(
                        'Chapter ${chapter.number}',
                        'अध्याय ${chapter.number}',
                      ),
                title: chapter.title,
                detail: figures.isEmpty
                    ? null
                    : state.label(
                        'Figure-only PDF pages $figures',
                        'केवल चित्र वाले PDF पेज $figures',
                      ),
              ),
            );
          }
          final slice = chapter.slices[index - 1];
          return Padding(
            padding: EdgeInsetsDirectional.only(
              start: (slice.depth - 1) * 12.0,
            ),
            child: Wag5ResultTile(
              state: state,
              book: book,
              slice: slice,
              inChapter: true,
            ),
          );
        },
      ),
    ),
  );
}

class Wag5ResultTile extends StatelessWidget {
  const Wag5ResultTile({
    super.key,
    required this.state,
    required this.book,
    required this.slice,
    this.inChapter = false,
  });
  final AppState state;
  final Wag5Book book;
  final BookSlice slice;
  final bool inChapter;

  @override
  Widget build(BuildContext context) => _BookRow(
    icon: inChapter ? Icons.description_outlined : Icons.menu_book_outlined,
    title: slice.title,
    detail: [
      if (!inChapter) slice.chapter,
      state.label('PDF page ${slice.page}', 'PDF पेज ${slice.page}'),
    ].join(' · '),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _BookArticle(
          state: state,
          book: book,
          slice: book.sections[slice.ordinal],
        ),
      ),
    ),
  );
}

class _BookHeading extends StatelessWidget {
  const _BookHeading({required this.label, required this.title, this.detail});
  final String label, title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: statusPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: type.labelLarge?.copyWith(color: linkInk)),
          const SizedBox(height: 6),
          Text(
            title,
            style: type.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.27,
              letterSpacing: 0,
            ),
          ),
          if (detail != null) ...[
            const SizedBox(height: 8),
            Text(detail!, style: type.bodyMedium?.copyWith(color: linkInk)),
          ],
        ],
      ),
    );
  }
}

class _BookRow extends StatelessWidget {
  const _BookRow({
    required this.icon,
    required this.title,
    this.detail,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
    horizontalTitleGap: 12,
    leading: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: statusPaper,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 19, color: linkInk),
    ),
    title: Text(
      title,
      style: const TextStyle(fontWeight: FontWeight.w700, height: 1.35),
    ),
    subtitle: detail == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(detail!, style: const TextStyle(color: linkInk)),
          ),
    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
    onTap: onTap,
  );
}

class _BookArticle extends StatelessWidget {
  const _BookArticle({
    required this.state,
    required this.book,
    required this.slice,
  });
  final AppState state;
  final Wag5Book book;
  final BookSlice slice;

  void _open(BuildContext context, BookSlice next) =>
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _BookArticle(state: state, book: book, slice: next),
        ),
      );

  Widget _pageLabel(int number) {
    final printed = book.pages[number - 1].printed;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 12),
      child: ContentCallout(
        icon: Icons.description_outlined,
        text: [
          state.label('PDF page $number', 'PDF पेज $number'),
          if (printed != null)
            state.label('Book page $printed', 'किताब का पेज $printed'),
        ].join(' · '),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chapter = book.chapters.firstWhere(
      (item) => item.number == slice.chapterNumber,
    );
    final index = chapter.slices.indexOf(slice);
    final blocks = slice.blocks;
    final children = chapter.slices
        .skip(index + 1)
        .takeWhile((item) => item.depth > slice.depth)
        .where((item) => item.depth == slice.depth + 1);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: contentAppBar(title: book.title),
      body: ReaderBody(
        child: SelectionArea(
          child: ListView(
            padding: readerInset,
            children: [
              ContentHeading(
                contextLabel: slice.chapter,
                title: slice.title,
                badge: Text(
                  state.label('Hindi source', 'हिंदी मूल'),
                  style: readerBodyText.copyWith(fontSize: 12, color: linkInk),
                ),
              ),
              if (blocks.isEmpty) ...[
                _pageLabel(slice.page),
                if (book.pages[slice.page - 1].figureOnly)
                  Text(
                    state.label(
                      'Figure page in the source PDF.',
                      'मूल PDF में यह चित्र वाला पेज है।',
                    ),
                  ),
              ],
              for (final (position, block) in blocks.indexed) ...[
                if (position == 0 || blocks[position - 1].page != block.page)
                  _pageLabel(block.page),
                if (block.rows case final List<List<String>> rows)
                  _BookTable(state: state, rows: rows)
                else
                  for (final paragraph in bookParagraphs(block.text!))
                    _BookParagraph(text: paragraph),
              ],
              if (children.isNotEmpty) ...[
                const Divider(),
                Text(
                  state.label('Subsections', 'उप-सेक्शन'),
                  style: readerBodyText.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: headerInk,
                  ),
                ),
                for (final child in children)
                  _BookRow(
                    icon: Icons.description_outlined,
                    title: child.title,
                    onTap: () => _open(context, child),
                  ),
              ],
              const Divider(),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: index == 0
                        ? null
                        : () => _open(context, chapter.slices[index - 1]),
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: Text(
                      state.label('Previous section', 'पिछला सेक्शन'),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: index + 1 == chapter.slices.length
                        ? null
                        : () => _open(context, chapter.slices[index + 1]),
                    icon: const Icon(Icons.chevron_right_rounded),
                    iconAlignment: IconAlignment.end,
                    label: Text(state.label('Next section', 'अगला सेक्शन')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookParagraph extends StatelessWidget {
  const _BookParagraph({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final child = switch (bookParagraphLabel(text)) {
      (type: BookLabelType.note, :final label, :final body) => ContentCallout(
        icon: Icons.info_outline_rounded,
        label: label,
        text: body,
        textSize: readerBodySize,
      ),
      (type: BookLabelType.heading, :final label, :final body) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              label,
              style: readerBodyText.copyWith(
                fontSize: 17,
                color: linkInk,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (body.isNotEmpty) Text(body, style: readerBodyText),
        ],
      ),
      (type: BookLabelType.step, :final label, :final body)
          when body.isNotEmpty =>
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 26),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: statusPaper,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: readerBodyText.copyWith(
                  fontSize: 13,
                  color: linkInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(body, style: readerBodyText)),
          ],
        ),
      _ => Text(text, style: readerBodyText),
    };
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: child);
  }
}

class _BookTable extends StatelessWidget {
  const _BookTable({required this.state, required this.rows});
  final AppState state;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final columns = rows.fold(1, (count, row) => math.max(count, row.length));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: ContentTable(
        minimumWidth: columns * 116.0,
        scrollHint: state.label(
          'Swipe to see more columns',
          'बाकी कॉलम देखने के लिए बाएँ स्वाइप करें',
        ),
        builder: (width) => Table(
          defaultColumnWidth: FixedColumnWidth(width / columns),
          border: TableBorder.all(color: hairline),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            for (final (index, row) in rows.indexed)
              TableRow(
                decoration: BoxDecoration(
                  color: index.isEven ? statusPaper : Colors.white,
                ),
                children: [
                  for (var column = 0; column < columns; column++)
                    Padding(
                      padding: const EdgeInsets.all(9),
                      child: Text(
                        column < row.length
                            ? bookParagraphs(
                                row[column],
                                tableCell: true,
                              ).join('\n')
                            : '',
                        style: readerBodyText.copyWith(
                          fontSize: 13.2,
                          height: 1.42,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
