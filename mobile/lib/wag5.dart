import 'tsd.dart';

typedef BookPage = ({int pdf, int? printed, bool figureOnly});

class Wag5Book {
  Wag5Book._(
    this.title,
    this.pages,
    this.chapters,
    this.sections,
    this._search,
  );

  factory Wag5Book.fromJson(Map<String, Object?> json) {
    final title = json['title'] as String;
    final pages = [
      for (final page in _objects(json['pages']))
        (
          pdf: page['number'] as int,
          printed: page['printed'] as int?,
          figureOnly: page['figureOnly'] as bool,
        ),
    ];
    final chapters = <BookChapter>[];
    final sections = <BookSlice>[];
    final entries = <TsdEntry>[];
    for (final chapter in _objects(json['chapters'])) {
      final number = chapter['number'] as int;
      final heading = chapter['title'] as String;
      final slices = <BookSlice>[];
      for (final section in _objects(chapter['slices'])) {
        final slice = BookSlice(
          ordinal: sections.length,
          chapterNumber: number,
          title: section['title'] as String,
          chapter: heading,
          page: section['page'] as int,
          depth: section['depth'] as int,
          blocks: _objects(section['blocks']).map(BookBlock.fromJson).toList(),
        );
        final id = sections.length.toString();
        sections.add(slice);
        slices.add(slice);
        entries.add(
          TsdEntry(
            id: id,
            articleKey: id,
            locale: 'hi',
            family: 'conventional',
            section: 'reference',
            title: slice.title,
            code: '',
            html: '',
            searchText: [
              title,
              heading,
              for (final block in slice.blocks) block.searchText,
            ].join(' '),
            source: title,
            sourceFile: '',
          ),
        );
      }
      chapters.add(
        BookChapter(
          number,
          heading,
          chapter['from'] as int,
          chapter['to'] as int,
          slices,
        ),
      );
    }
    return Wag5Book._(title, pages, chapters, sections, TsdSearch(entries));
  }

  final String title;
  final List<BookPage> pages;
  final List<BookChapter> chapters;
  final List<BookSlice> sections;
  final TsdSearch _search;

  static const _terms = {
    'rotary': 'रोटरी',
    'switch': 'स्विच',
    'relay': 'रिले',
    'contactor': 'कॉन्टेक्टर',
    'traction': 'ट्रैक्शन',
    'motor': 'मोटर',
    'circuit': 'सर्किट',
    'brake': 'ब्रेक',
    'fuse': 'फ्यूज',
    'position': 'पोजीशन',
  };

  List<BookSlice> find(String query) {
    final normalized = normalizeSearch(query);
    final translated = normalized
        .split(' ')
        .map((word) => _terms[word] ?? word)
        .join(' ');
    final ids = <String>{
      for (final entry in _search.find(normalized, 'hi')) entry.id,
      if (translated != normalized)
        for (final entry in _search.find(translated, 'hi')) entry.id,
    };
    return [for (final id in ids) sections[int.parse(id)]];
  }
}

class BookChapter {
  const BookChapter(this.number, this.title, this.from, this.to, this.slices);
  final int number, from, to;
  final String title;
  final List<BookSlice> slices;
}

class BookSlice {
  const BookSlice({
    required this.ordinal,
    required this.chapterNumber,
    required this.title,
    required this.chapter,
    required this.page,
    required this.depth,
    required this.blocks,
  });
  final String title, chapter;
  final int ordinal, chapterNumber, page, depth;
  final List<BookBlock> blocks;
}

class BookBlock {
  const BookBlock(this.page, this.text, this.rows);

  factory BookBlock.fromJson(Map<String, Object?> json) => BookBlock(
    json['page'] as int,
    json['text'] as String?,
    (json['rows'] as List<Object?>?)
        ?.map((row) => (row as List<Object?>).cast<String>())
        .toList(),
  );

  final int page;
  final String? text;
  final List<List<String>>? rows;

  String get searchText => text ?? rows!.expand((row) => row).join(' ');
}

// PDF text retains a newline at the end of each printed line. Keep logical
// breaks in the reader and let Flutter wrap each paragraph to the screen.
List<String> bookParagraphs(String source, {bool tableCell = false}) {
  final paragraphs = <String>[];
  final lines = <String>[];
  var previousWasRow = false;

  void flush() {
    if (lines.isEmpty) return;
    paragraphs.add(lines.join(' '));
    lines.clear();
  }

  for (final raw in source.split(_lineBreak)) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
      continue;
    }
    final isRow = line.contains('\t') || _printedDivider.hasMatch(line);
    if (previousWasRow ||
        isRow ||
        bookParagraphLabel(line) != null ||
        (tableCell && _cellLabel.hasMatch(line))) {
      flush();
    }
    lines.add(line.replaceAll(_tabSpacing, '  '));
    previousWasRow = isRow;
  }
  flush();
  return paragraphs;
}

final _lineBreak = RegExp(r'\r\n?|\n|\u2028|\u2029');
final _tabSpacing = RegExp(r' *\t[ \t]*');
final _printedDivider = RegExp(r'^-{2,}[0OoXx]{2,}-{2,}$');

enum BookLabelType { note, heading, step }

({BookLabelType type, String label, String body})? bookParagraphLabel(
  String text,
) {
  final match = _paragraphStart.firstMatch(text);
  if (match == null) return null;
  final type = match.namedGroup('note') != null
      ? BookLabelType.note
      : match.namedGroup('heading') != null
      ? BookLabelType.heading
      : BookLabelType.step;
  return (
    type: type,
    label: match.group(0)!,
    body: text.substring(match.end).trimLeft(),
  );
}

final _paragraphStart = RegExp(
  r'^(?:(?<note>(?:नोट|सावधानी|चेतावनी|ध्यान दें|Note|Caution|Warning)\s*[:：–-]+)|'
  r'(?<heading>(?:कारण|निवारण|कार्य|परीक्षण|उदाहरण)\s*[:：–-]+)|'
  r'[•▪●◦➢√]|[-*](?=\s)|-(?=[\u0900-\u097f])|'
  r'\(?[0-9०-९]{1,3}\)|[0-9०-९]{1,3}\.(?![0-9०-९])|'
  r'\(?(?:[a-z]|[ivxlcdm]{2,5}|[कखगघङचछजझटठडढणतथदधनपफबभमयरणलवशषसह])\)|'
  r'[a-z]\.(?=\s))',
  caseSensitive: false,
);
final _cellLabel = RegExp(
  r'^(?:कट\s*(?:इन|आउट)|cut[ -]?(?:in|out))(?=\s|[:–-]|$)',
  caseSensitive: false,
);

Iterable<Map<String, Object?>> _objects(Object? value) =>
    (value as List<Object?>).cast<Map<String, Object?>>();
