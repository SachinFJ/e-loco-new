import 'dart:math' as math;

class TsdEntry {
  const TsdEntry({
    required this.id,
    required this.articleKey,
    required this.locale,
    required this.family,
    required this.section,
    required this.title,
    required this.code,
    required this.html,
    required this.searchText,
    required this.source,
    required this.sourceFile,
    this.faultGroups = const [],
    this.directoryGroup = '',
    this.directoryOrder = 0,
    this.quiz,
  });

  factory TsdEntry.fromJson(Map<String, Object?> json) => TsdEntry(
    id: json['id']! as String,
    articleKey: json['articleKey']! as String,
    locale: json['locale']! as String,
    family: json['family']! as String,
    section: json['section']! as String,
    title: json['title']! as String,
    code: json['code']! as String,
    html: json['html']! as String,
    searchText: json['searchText']! as String,
    source: json['source']! as String,
    sourceFile: json['sourceFile']! as String,
    faultGroups:
        (json['faultGroups'] as List<Object?>?)?.cast<String>() ?? const [],
    directoryGroup: json['directoryGroup'] as String? ?? '',
    directoryOrder: json['directoryOrder'] as int? ?? 0,
    quiz: switch (json['quiz']) {
      final Map<String, Object?> value => DirectoryQuizQuestion.fromJson(value),
      _ => null,
    },
  );

  final String id, articleKey, locale, family, section, title, code, html;
  final String searchText, source, sourceFile;
  final List<String> faultGroups;
  final String directoryGroup;
  final int directoryOrder;
  final DirectoryQuizQuestion? quiz;
  bool get inDirectory => directoryGroup.isNotEmpty;
  static final _acKey = RegExp(r'^conventional-ac-tsd-topic-(\d{2})-\d{3}$');
  int? get conventionalChapter => family == 'conventional'
      ? int.tryParse(_acKey.firstMatch(articleKey)?.group(1) ?? '')
      : null;
  int? get trafficChapter =>
      family == 'traffic' && articleKey.startsWith('traffic-hindi-notes-topic-')
      ? int.tryParse(articleKey.split('-').reversed.elementAt(1))
      : null;
  IllustratedBook? get illustratedBook =>
      IllustratedBook.fromArticleKey(articleKey);
  String? get topicChapter =>
      illustratedBook != null && articleKey.contains('-topic-')
      ? articleKey.split('-').reversed.elementAt(1)
      : null;
  bool get isBookTopic => topicChapter != null;
  int? get manualChapter {
    if (illustratedBook != IllustratedBook.hindiManual) return null;
    final number = int.tryParse(topicChapter ?? '');
    return number != null && number >= 1 && number <= 16 ? number : null;
  }

  // Cached editions had a scan footer after every short paragraph.
  String get readerHtml =>
      isBookTopic ? html.split(_archiveFooter).first : html;
  String get readingTitle =>
      isBookTopic && code.isNotEmpty && title.startsWith('$code · ')
      ? title.substring(code.length + 3)
      : title;
  Iterable<String> get imageIds =>
      _imageSource.allMatches(readerHtml).map((match) => match.group(1)!);
}

final _archiveFooter = RegExp(
  r'<hr\s*/?><h4>(?:View original|मूल प्रति देखें)</h4>',
);
final _imageSource = RegExp(r'''(?:src|href)=["']media/([0-9a-f]{64})["']''');

enum IllustratedBook {
  abb('abb-location-', 'ABB Equipment Locations', 'ABB उपकरण लोकेशन'),
  underframe(
    'underframe-checking-',
    'Underframe Checking',
    'अंडरफ्रेम की जाँच',
  ),
  quickTips(
    'three-phase-quick-tips-',
    'Three Phase Quick Tips',
    'तीन फेज़ क्विक टिप्स',
  ),
  hindiManual(
    'three-phase-hindi-manual-',
    'Three Phase Hindi Manual',
    'तीन फेज़ हिंदी पुस्तिका',
  ),
  mcbReset('three-phase-mcb-reset-', 'MCB Reset', 'MCB रीसेट');

  const IllustratedBook(this.articlePrefix, this.en, this.hi);
  final String articlePrefix, en, hi;

  bool get isEquipmentReference => this == abb || this == underframe;
  bool get downloadsOnDemand => !isEquipmentReference && this != mcbReset;

  String title(String locale) => localized(locale, en, hi);

  static IllustratedBook? fromArticleKey(String articleKey) => values
      .where((book) => articleKey.startsWith(book.articlePrefix))
      .firstOrNull;
}

class DirectoryQuizQuestion {
  const DirectoryQuizQuestion(
    this.question,
    this.options,
    this.correct,
    this.level,
  );
  factory DirectoryQuizQuestion.fromJson(Map<String, Object?> json) =>
      DirectoryQuizQuestion(
        json['question']! as String,
        (json['options']! as List<Object?>).cast<String>(),
        json['correct']! as int,
        json['level']! as String,
      );
  final String question, level;
  final List<String> options;
  final int correct;
}

enum TsdSearchScope {
  library,
  threePhaseFaultNumber,
  threePhaseFaultMessage,
  directory,
  directoryFaultNumber,
  directoryFault,
  directoryTopics,
  directoryImages;

  bool get byNumber =>
      this == threePhaseFaultNumber || this == directoryFaultNumber;
  bool get inDirectory => index >= directory.index;

  bool includes(TsdEntry entry, String locale) {
    if (entry.locale !=
        (inDirectory && entry.illustratedBook == null ? 'en' : locale)) {
      return false;
    }
    if (this == library) return true;
    if (entry.isBookTopic &&
        entry.code.isNotEmpty &&
        (byNumber ||
            this == threePhaseFaultMessage ||
            this == directoryFault)) {
      return true;
    }
    if (entry.family != 'three-phase' || entry.inDirectory != inDirectory) {
      return false;
    }
    return switch (this) {
      directoryTopics =>
        entry.directoryGroup == 'tests' ||
            entry.directoryGroup == 'instructions',
      directoryImages =>
        entry.directoryGroup == 'circuits' ||
            entry.directoryGroup == 'locations',
      directoryFault ||
      directoryFaultNumber => entry.directoryGroup == 'faults',
      threePhaseFaultMessage =>
        entry.section == 'faults' || entry.faultGroups.isNotEmpty,
      _ => true,
    };
  }
}

String localized(String locale, String en, String hi) =>
    locale == 'hi' ? hi : en;

const familyIds = ['three-phase', 'conventional', 'emu-memu'];
const sectionIds = [
  'quick',
  'faults',
  'equipment',
  'circuits',
  'brakes',
  'instructions',
  'reference',
];

String familyName(String id, String locale) => switch (id) {
  'traffic' => localized(locale, 'Traffic', 'ट्रैफिक'),
  'three-phase' => localized(locale, 'Three Phase', 'तीन फेज़'),
  'conventional' => localized(locale, 'Conventional', 'कन्वेंशनल'),
  'emu-memu' => 'EMU / MEMU',
  _ => id,
};

String sectionName(String id, String locale) => switch (id) {
  'quick' => localized(locale, 'Quick troubleshooting', 'शीघ्र दोष निवारण'),
  'faults' => localized(
    locale,
    'Detailed troubleshooting',
    'विस्तृत दोष निवारण',
  ),
  'equipment' => localized(locale, 'Equipment locations', 'उपकरणों का स्थान'),
  'circuits' => localized(locale, 'Locomotive circuits', 'लोकोमोटिव सर्किट'),
  'brakes' => localized(locale, 'Brake systems', 'ब्रेक सिस्टम'),
  'instructions' => localized(
    locale,
    'Instructions and procedures',
    'निर्देश और प्रक्रियाएँ',
  ),
  'reference' => localized(locale, 'Reference', 'संदर्भ'),
  _ => id,
};

String normalizeSearch(String value) {
  final result = StringBuffer();
  var separator = false;
  var previousWasDigit = false;
  for (final unit in value.toLowerCase().codeUnits) {
    if (unit == 0x200c || unit == 0x200d) continue;
    final devanagariDigit = unit >= 0x966 && unit <= 0x96f;
    final digit = devanagariDigit || (unit >= 0x30 && unit <= 0x39);
    final latin =
        (unit >= 0x61 && unit <= 0x7a) || (unit >= 0xc0 && unit <= 0x24f);
    final devanagari =
        unit >= 0x900 && unit <= 0x97f && unit != 0x964 && unit != 0x965;
    if (!digit && !latin && !devanagari) {
      separator = result.isNotEmpty;
      continue;
    }
    if (result.isNotEmpty && (separator || previousWasDigit != digit)) {
      result.writeCharCode(0x20);
    }
    result.writeCharCode(devanagariDigit ? unit - 0x966 + 0x30 : unit);
    previousWasDigit = digit;
    separator = false;
  }
  return result.toString();
}

class _IndexedEntry {
  _IndexedEntry(this.entry)
    : title = normalizeSearch(entry.title),
      code = normalizeSearch(entry.code).replaceAll(' ', ''),
      body = normalizeSearch(entry.searchText);

  final TsdEntry entry;
  final String title, code, body;
  late final List<String> titleWords = title.split(' ');
}

class TsdSearch {
  TsdSearch(List<TsdEntry> entries)
    : _index = entries.map(_IndexedEntry.new).toList(growable: false);

  final List<_IndexedEntry> _index;
  static final _fullFaultCode = RegExp(r'^f\d{4}p\d+$');

  List<TsdEntry> find(
    String query,
    String locale, {
    TsdSearchScope scope = TsdSearchScope.library,
  }) {
    final normalized = normalizeSearch(query);
    if (normalized.isEmpty) return const [];
    final compact = normalized.replaceAll(' ', '');
    final exactFaultQuery = _fullFaultCode.hasMatch(compact);
    final queryWords = normalized.split(' ');
    final hits = <({TsdEntry entry, int score})>[];
    for (final candidate in _index) {
      final entry = candidate.entry;
      if (!scope.includes(entry, locale)) continue;
      final score = scope.byNumber
          ? _rankFaultNumber(candidate.code, compact)
          : _rank(candidate, normalized, compact, queryWords, exactFaultQuery);
      if (score <= 0) continue;
      hits.add((entry: candidate.entry, score: score));
    }
    hits.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.entry.title.compareTo(b.entry.title);
    });
    final seen = <String>{};
    return hits
        .map((hit) => hit.entry)
        .where((entry) => seen.add(entry.articleKey))
        .toList(growable: false);
  }

  int _rankFaultNumber(String code, String query) {
    final digits = query.startsWith('f') ? query.substring(1) : query;
    if (digits.length < 2 || code.isEmpty) return 0;
    final number = code.startsWith('f') ? code.substring(1) : code;
    if (number == digits) return 160;
    return number.startsWith(digits) ? 125 : 0;
  }

  int _rank(
    _IndexedEntry candidate,
    String query,
    String compact,
    List<String> words,
    bool exactFaultQuery,
  ) {
    if (candidate.code == compact) return 160;
    if (compact.length >= 4 && candidate.code.startsWith(compact)) return 125;
    if (exactFaultQuery && ' ${candidate.title} '.contains(' $query ')) {
      return 130;
    }
    if (candidate.title == query) return 110;
    if (candidate.title.startsWith(query)) return 95;
    if (candidate.title.contains(query)) return 80;
    if (query.length < 2) return 0;
    if (candidate.body.contains(query)) return 44;
    var score = 0;
    for (final word in words) {
      if (candidate.titleWords.contains(word)) {
        score += 28;
      } else if (word.length >= 2 &&
          candidate.titleWords.any((token) => token.startsWith(word))) {
        score += 21;
      } else if (word.length >= 4 &&
          candidate.titleWords.any((token) => _similar(word, token))) {
        score += 16;
      } else if (word.length >= 3 && candidate.body.contains(word)) {
        score += 5;
      } else {
        return 0;
      }
    }
    return score;
  }

  bool _similar(String first, String second) {
    final limit = first.length >= 8 ? 2 : 1;
    if ((first.length - second.length).abs() > limit) return false;
    var previous = List<int>.generate(second.length + 1, (index) => index);
    var beforePrevious = previous;
    for (var i = 1; i <= first.length; i++) {
      final row = List<int>.filled(second.length + 1, i);
      for (var j = 1; j <= second.length; j++) {
        final substitution =
            previous[j - 1] + (first[i - 1] == second[j - 1] ? 0 : 1);
        row[j] = math.min(
          substitution,
          math.min(previous[j] + 1, row[j - 1] + 1),
        );
        if (i > 1 &&
            j > 1 &&
            first[i - 1] == second[j - 2] &&
            first[i - 2] == second[j - 1]) {
          row[j] = math.min(row[j], beforePrevious[j - 2] + 1);
        }
      }
      beforePrevious = previous;
      previous = row;
    }
    return previous.last <= limit;
  }
}
