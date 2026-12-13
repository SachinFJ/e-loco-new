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

Iterable<Map<String, Object?>> _objects(Object? value) =>
    (value as List<Object?>).cast<Map<String, Object?>>();
