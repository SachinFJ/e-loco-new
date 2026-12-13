import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';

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
        body: SafeArea(
          child: book == null
              ? _BookDownload(state: state)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                      child: TextField(
                        controller: _query,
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
                          suffixIcon: IconButton(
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
                                    16,
                                    4,
                                    16,
                                    16,
                                  ),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  itemCount: matches.length,
                                  separatorBuilder: (_, _) =>
                                      const Divider(height: 1),
                                  itemBuilder: (_, index) => Wag5ResultTile(
                                    state: state,
                                    book: book,
                                    slice: matches[index],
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: book.chapters.length + 1,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Text(
              state.label(
                '$chapters chapters · ${book.pages.length} PDF pages · Hindi source',
                '$chapters अध्याय · ${book.pages.length} PDF पेज · हिंदी मूल',
              ),
            ),
          );
        }
        final chapter = book.chapters[index - 1];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(
            chapter.number == 0
                ? chapter.title
                : '${chapter.number}. ${chapter.title}',
          ),
          subtitle: Text(
            state.label(
              'PDF pages ${chapter.from}–${chapter.to}',
              'PDF पेज ${chapter.from}–${chapter.to}',
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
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
    body: SafeArea(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    chapter.title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (figures.isNotEmpty)
                    Text(
                      state.label(
                        'Figure-only PDF pages $figures',
                        'केवल चित्र वाले PDF पेज $figures',
                      ),
                    ),
                ],
              ),
            );
          }
          final slice = chapter.slices[index - 1];
          return Padding(
            padding: EdgeInsetsDirectional.only(
              start: (slice.depth - 1) * 10.0,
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
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: Icon(
      inChapter ? Icons.description_outlined : Icons.menu_book_outlined,
    ),
    title: Text(slice.title),
    subtitle: Text(
      [
        if (!inChapter) slice.chapter,
        state.label('PDF page ${slice.page}', 'PDF पेज ${slice.page}'),
      ].join(' · '),
    ),
    trailing: const Icon(Icons.chevron_right_rounded),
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

  Widget _pageLabel(BuildContext context, int number) {
    final printed = book.pages[number - 1].printed;
    return Padding(
      padding: const EdgeInsets.only(top: 11, bottom: 7),
      child: Text(
        [
          state.label('PDF page $number', 'PDF पेज $number'),
          if (printed != null)
            state.label('Book page $printed', 'किताब का पेज $printed'),
        ].join(' · '),
        style: Theme.of(context).textTheme.labelMedium,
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
      appBar: handbookAppBar(title: Text(book.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text(slice.chapter, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 5),
            Text(
              slice.title,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const Divider(),
            if (blocks.isEmpty) ...[
              _pageLabel(context, slice.page),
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
                _pageLabel(context, block.page),
              if (block.rows case final List<List<String>> rows)
                _BookTable(rows: rows)
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: SelectableText(
                    block.text!,
                    style: const TextStyle(fontSize: 16, height: 1.55),
                  ),
                ),
            ],
            if (children.isNotEmpty) ...[
              const Divider(),
              Text(
                state.label('Subsections', 'उप-सेक्शन'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              for (final child in children)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(child.title),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _open(context, child),
                ),
            ],
            const Divider(),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: index == 0
                      ? null
                      : () => _open(context, chapter.slices[index - 1]),
                  icon: const Icon(Icons.chevron_left_rounded),
                  label: Text(state.label('Previous section', 'पिछला सेक्शन')),
                ),
                TextButton.icon(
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
    );
  }
}

class _BookTable extends StatelessWidget {
  const _BookTable({required this.rows});
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = rows.fold(1, (count, row) => math.max(count, row.length));
      final width = math.max(108.0, constraints.maxWidth / columns);
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: FixedColumnWidth(width),
            border: TableBorder.all(color: hairline),
            children: [
              for (final (index, row) in rows.indexed)
                TableRow(
                  decoration: BoxDecoration(
                    color: index.isEven ? statusPaper : Colors.white,
                  ),
                  children: [
                    for (var column = 0; column < columns; column++)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: SelectableText(
                          column < row.length ? row[column] : '',
                          style: const TextStyle(fontSize: 14, height: 1.35),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      );
    },
  );
}
