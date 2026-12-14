import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_html_table/flutter_html_table.dart';

import 'content_reader.dart';
import 'design.dart';
import 'diagram_viewer.dart';
import 'directory_quiz.dart';
import 'state.dart';
import 'tsd.dart';
import 'wag5.dart';
import 'wag5_reader.dart';

IconData _sectionIcon(String section) => switch (section) {
  'quick' => Icons.handyman_outlined,
  'faults' => Icons.assignment_outlined,
  'equipment' => Icons.location_on_outlined,
  'circuits' => Icons.account_tree_outlined,
  'brakes' => Icons.album_outlined,
  'instructions' => Icons.description_outlined,
  _ => Icons.book_outlined,
};

List<TsdEntry> _articlesForLanguage(Iterable<TsdEntry> entries, String locale) {
  final articles = {
    for (final entry in entries)
      if (entry.locale == locale) entry.articleKey: entry,
  };
  return articles.values.toList()
    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
}

void _openArticle(BuildContext context, AppState state, TsdEntry entry) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => ArticleScreen(state: state, selected: entry),
    ),
  );
}

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: handbookAppBar(
        title: const Row(
          children: [
            RailEmblem(),
            SizedBox(width: 7),
            Flexible(
              child: Text(
                appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          LanguageSwitch(state: state, dark: true),
          IconButton(
            tooltip: state.label('Profile', 'प्रोफ़ाइल'),
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _ProfileScreen(state: state),
              ),
            ),
          ),
        ],
      ),
      body: ReaderBody(
        child: RefreshIndicator(
          onRefresh: state.refresh,
          edgeOffset: MediaQuery.paddingOf(context).top,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              if (!state.offline || state.entries.isEmpty)
                AspectRatio(
                  aspectRatio: 2.35,
                  child: Image.asset(
                    'assets/locomotive-hero.png',
                    fit: BoxFit.cover,
                    alignment: const Alignment(0.5, 0.25),
                    excludeFromSemantics: true,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _DirectoryHeading(
                      state.label(
                        'Electric locomotive TSD',
                        'इलेक्ट्रिक लोको TSD',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: statusPaper,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: hairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        minTileHeight: 64,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        leading: const Icon(
                          Icons.search_rounded,
                          color: ink,
                          size: 24,
                        ),
                        title: Text(
                          state.label(
                            'Search by fault code or topic',
                            'फ़ॉल्ट कोड या विषय खोजें',
                          ),
                          style: const TextStyle(
                            color: ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: const FaultCode('F0101 P1'),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) => _SearchScreen(state: state),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: _CacheStatus(state: state),
                    ),
                    for (final family in familyIds) ...[
                      const Divider(height: 1),
                      _FamilyTile(state: state, family: family),
                      if (family == 'three-phase') ...[
                        const Divider(height: 1),
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          leading: const Icon(
                            Icons.menu_book_outlined,
                            size: 23,
                            color: ink,
                          ),
                          title: Text(
                            state.label(
                              'Three Phase Troubleshooting Directory',
                              'तीन फेज़ दोष निवारण निर्देशिका',
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                          ),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => _DirectoryMenu(state: state),
                            ),
                          ),
                        ),
                      ],
                    ],
                    const Divider(height: 1),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _DirectoryPage { home, troubleshooting, manual, search }

class _DirectoryMenu extends StatelessWidget {
  const _DirectoryMenu({required this.state, this.page = _DirectoryPage.home});
  final AppState state;
  final _DirectoryPage page;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      void open(Widget screen) => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => screen));
      _NavigationTile tile(
        String en,
        String hi,
        IconData icon,
        Widget screen, {
        bool primary = false,
      }) => _NavigationTile(
        label: state.label(en, hi),
        icon: icon,
        primary: primary,
        onTap: () => open(screen),
      );
      Widget menu(_DirectoryPage page) =>
          _DirectoryMenu(state: state, page: page);
      Widget search(TsdSearchScope scope) =>
          _SearchScreen(state: state, scope: scope);
      Widget list(String group, String en, String hi) =>
          _DirectoryDocuments(state: state, group: group, en: en, hi: hi);
      final (en, hi, tiles) = switch (page) {
        _DirectoryPage.home => (
          'Three Phase Troubleshooting Directory',
          'तीन फेज़ दोष निवारण निर्देशिका',
          [
            tile(
              'Troubleshooting Directory',
              'दोष निवारण निर्देशिका',
              Icons.folder_outlined,
              menu(_DirectoryPage.troubleshooting),
              primary: true,
            ),
            tile(
              'Operating Manual',
              'संचालन पुस्तिका',
              Icons.menu_book_outlined,
              menu(_DirectoryPage.manual),
            ),
            tile(
              'Search',
              'खोजें',
              Icons.search_rounded,
              menu(_DirectoryPage.search),
            ),
            tile(
              'Quiz',
              'क्विज़',
              Icons.quiz_outlined,
              DirectoryQuizScreen(state: state),
            ),
          ],
        ),
        _DirectoryPage.troubleshooting => (
          'Troubleshooting Directory',
          'दोष निवारण निर्देशिका',
          [
            tile(
              'Fault Number',
              'फ़ॉल्ट नंबर',
              Icons.tag_rounded,
              search(TsdSearchScope.directoryFaultNumber),
              primary: true,
            ),
            tile(
              'Other Faults',
              'अन्य दोष',
              Icons.warning_amber_rounded,
              list('other-faults', 'Other Faults', 'अन्य दोष'),
            ),
          ],
        ),
        _DirectoryPage.manual => (
          'Operating Manual',
          'संचालन पुस्तिका',
          [
            for (final book in IllustratedBook.values.where(
              (book) => !book.isEquipmentReference,
            ))
              tile(
                book.en,
                book.hi,
                book == IllustratedBook.quickTips
                    ? Icons.bolt_rounded
                    : Icons.menu_book_outlined,
                _IllustratedBookScreen(state: state, book: book),
              ),
            tile(
              'Circuits',
              'सर्किट',
              Icons.account_tree_outlined,
              list('circuits', 'Circuits', 'सर्किट'),
              primary: true,
            ),
            tile(
              'Locations',
              'उपकरणों के स्थान',
              Icons.location_on_outlined,
              list('locations', 'Locations', 'उपकरणों के स्थान'),
            ),
            tile(
              'Tests',
              'जाँच',
              Icons.fact_check_outlined,
              list('tests', 'Tests', 'जाँच'),
            ),
            tile(
              'Instructions',
              'निर्देश',
              Icons.description_outlined,
              list('instructions', 'Instructions', 'निर्देश'),
            ),
          ],
        ),
        _DirectoryPage.search => (
          'Search Directory',
          'निर्देशिका खोजें',
          [
            tile(
              'Topicwise',
              'विषय के अनुसार',
              Icons.subject_rounded,
              search(TsdSearchScope.directoryTopics),
            ),
            tile(
              'Fault Codewise',
              'फ़ॉल्ट कोड के अनुसार',
              Icons.tag_rounded,
              search(TsdSearchScope.directoryFaultNumber),
            ),
            tile(
              'Faultwise',
              'फ़ॉल्ट संदेश के अनुसार',
              Icons.warning_amber_rounded,
              search(TsdSearchScope.directoryFault),
            ),
            tile(
              'Circuits & Locations',
              'सर्किट और स्थान',
              Icons.account_tree_outlined,
              search(TsdSearchScope.directoryImages),
            ),
          ],
        ),
      };
      return Scaffold(
        appBar: handbookAppBar(
          title: const Text(appName),
          actions: [
            LanguageSwitch(state: state, dark: true),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: state.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _SectionBanner(state.label(en, hi)),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!state.entries.any((entry) => entry.inDirectory))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _CacheStatus(state: state),
                        ),
                      if (page == _DirectoryPage.search) ...[
                        FilledButton.icon(
                          onPressed: () =>
                              open(search(TsdSearchScope.directory)),
                          icon: const Icon(Icons.search_rounded),
                          label: Text(
                            state.label(
                              'Search entire directory',
                              'पूरी निर्देशिका खोजें',
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(state.label('Browse by', 'इसके अनुसार देखें')),
                        const SizedBox(height: 8),
                      ],
                      if (page == _DirectoryPage.home ||
                          page == _DirectoryPage.manual)
                        _NavigationGrid(children: tiles)
                      else
                        for (final tile in tiles)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _NavigationTile(
                              label: tile.label,
                              icon: tile.icon,
                              onTap: tile.onTap,
                              primary: tile.primary,
                              compact: true,
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _DirectoryDocuments extends StatelessWidget {
  const _DirectoryDocuments({
    required this.state,
    required this.group,
    required this.en,
    required this.hi,
  });
  final AppState state;
  final String group, en, hi;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      final entries =
          state.entries
              .where(
                (entry) =>
                    entry.directoryGroup == group &&
                    entry.illustratedBook == null,
              )
              .toList()
            ..sort((left, right) {
              final byOrder = left.directoryOrder.compareTo(
                right.directoryOrder,
              );
              return byOrder == 0 ? left.title.compareTo(right.title) : byOrder;
            });
      return Scaffold(
        appBar: handbookAppBar(
          title: Text(state.label(en, hi)),
          actions: [
            LanguageSwitch(state: state),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (group == 'locations')
                for (final book in IllustratedBook.values.where(
                  (book) => book.isEquipmentReference,
                ))
                  _IllustratedBookLink(state: state, book: book),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          state.label(
                            'Download the directory to see this section.',
                            'यह सेक्शन देखने के लिए निर्देशिका डाउनलोड करें।',
                          ),
                        ),
                      )
                    : _EntryList(
                        state: state,
                        entries: entries,
                        showTestGroups: group == 'tests',
                        heading: group == 'other-faults'
                            ? null
                            : state.label(en, hi),
                        icon: switch (group) {
                          'circuits' => Icons.account_tree_outlined,
                          'locations' => Icons.location_on_outlined,
                          'tests' => Icons.fact_check_outlined,
                          _ => Icons.menu_book_outlined,
                        },
                        highlightFirst: group != 'tests',
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _DirectoryHeading extends StatelessWidget {
  const _DirectoryHeading(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Text(
    title,
    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
      color: ink,
      fontWeight: FontWeight.w700,
      height: 1.2,
    ),
  );
}

class _IllustratedBookLink extends StatelessWidget {
  const _IllustratedBookLink({required this.state, required this.book});
  final AppState state;
  final IllustratedBook book;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: _NavigationTile(
      label: book.title(state.locale),
      icon: switch (book) {
        IllustratedBook.abb => Icons.location_on_outlined,
        IllustratedBook.underframe => Icons.fact_check_outlined,
        IllustratedBook.quickTips => Icons.bolt_rounded,
        IllustratedBook.hindiManual => Icons.menu_book_outlined,
      },
      compact: true,
      primary: true,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _IllustratedBookScreen(state: state, book: book),
        ),
      ),
    ),
  );
}

List<TsdEntry> _illustratedPages(AppState state, IllustratedBook book) =>
    state.entries
        .where(
          (entry) =>
              entry.illustratedBook == book && entry.locale == state.locale,
        )
        .toList()
      ..sort((a, b) => a.directoryOrder.compareTo(b.directoryOrder));

class _IllustratedBookScreen extends StatefulWidget {
  const _IllustratedBookScreen({required this.state, required this.book});
  final AppState state;
  final IllustratedBook book;

  @override
  State<_IllustratedBookScreen> createState() => _IllustratedBookScreenState();
}

class _IllustratedBookScreenState extends State<_IllustratedBookScreen> {
  static const _abbGroups = [
    (1, 9, 'Locomotive data', 'लोकोमोटिव डेटा'),
    (10, 13, 'Machine-room layouts', 'मशीन रूम लेआउट'),
    (14, 21, 'Cab and driver’s controls', 'कैब और ड्राइवर के नियंत्रण'),
    (
      22,
      33,
      'Pumps, blowers and pressure switches',
      'पंप, ब्लोअर और प्रेशर स्विच',
    ),
    (34, 46, 'HB and SB cubicles', 'HB और SB पैनल'),
    (47, 49, 'E-70 brake panel', 'E-70 ब्रेक पैनल'),
    (50, 54, 'Underframe and bogies', 'अंडरफ्रेम और बोगी'),
    (55, 55, 'Credits', 'आभार'),
  ];
  static const _underframeGroups = [
    (
      1,
      4,
      'Circular and inspection checklists',
      'परिपत्र और निरीक्षण चेकलिस्ट',
    ),
    (5, 8, 'Bogie layouts and earth shunts', 'बोगी लेआउट और अर्थ शंट'),
    (9, 16, 'Couplers, guards and sanding gear', 'कपलर, गार्ड और सैंडर'),
    (
      17,
      23,
      'Brake rigging, cylinders and hoses',
      'ब्रेक गियरिंग, सिलिंडर और होज़',
    ),
    (
      24,
      27,
      'Battery box, compressor and transformer',
      'बैटरी बॉक्स, कंप्रेसर और ट्रांसफॉर्मर',
    ),
    (
      28,
      37,
      'Traction links and axle guide rods',
      'ट्रैक्शन लिंक और एक्सल गाइड रॉड',
    ),
    (38, 42, 'Hurth coupling and motor supports', 'हर्थ कपलिंग और मोटर सपोर्ट'),
    (43, 49, 'Gear case and mounting', 'गियर केस और माउंटिंग'),
    (50, 57, 'Suspension springs and dampers', 'सस्पेंशन स्प्रिंग और डैम्पर'),
    (
      58,
      64,
      'WAP-4 and WAG-7 conventional references',
      'WAP-4 और WAG-7 कन्वेंशनल संदर्भ',
    ),
  ];
  static const _quickTipsGroups = [
    (1, 8, 'Bogie isolation and switches', 'बोगी आइसोलेशन और स्विच'),
    (9, 16, 'Breakers, traction and MU', 'ब्रेकर, ट्रैक्शन और MU'),
    (17, 21, 'IGBT converters and cooling', 'IGBT कन्वर्टर और कूलिंग'),
    (
      22,
      27,
      'TPWS, radar and auxiliary equipment',
      'TPWS, रडार और सहायक उपकरण',
    ),
    (
      28,
      41,
      'Air pressure, brakes and speed limits',
      'एयर प्रेशर, ब्रेक और गति',
    ),
    (
      42,
      51,
      'VCB, voltage and converter faults',
      'VCB, वोल्टेज और कन्वर्टर दोष',
    ),
    (52, 59, 'Cab controls, relays and lights', 'कैब नियंत्रण, रिले और लाइट'),
  ];
  static const _hindiManualGroups = [
    (1, 8, 'Front matter and contents', 'प्रारंभिक पृष्ठ और विषय सूची'),
    (9, 10, 'Technical data', 'तकनीकी डेटा'),
    (11, 13, 'General features', 'सामान्य विशेषताएँ'),
    (14, 15, 'Advantages of three-phase locomotives', 'तीन फेज़ लोको के फायदे'),
    (16, 21, 'Mechanical features', 'यांत्रिक विशेषताएँ'),
    (22, 24, 'Abbreviations', 'संक्षिप्त नाम'),
    (25, 27, 'Battery', 'बैटरी'),
    (28, 52, 'Equipment locations', 'विविध लोकेशन'),
    (53, 76, 'High-voltage equipment', 'उच्च वोल्टेज के उपकरण'),
    (77, 93, 'Air circuit and brake system', 'एयर सर्किट और ब्रेक सिस्टम'),
    (94, 107, 'Locomotive preparation', 'लोको तैयार करना'),
    (108, 123, 'Modified Knorr CCB', 'मॉडिफाइड नॉर कंप्यूटर कंट्रोल ब्रेक'),
    (124, 132, 'Protection schemes', 'बचावात्मक योजनाएँ'),
    (133, 161, 'Display screens', 'डिस्प्ले स्क्रीन'),
    (162, 166, 'Multiple-unit operation', 'मल्टीपल यूनिट ऑपरेशन'),
    (167, 172, 'Dead locomotive movement', 'डेड लोको संचालन'),
    (
      173,
      174,
      'Do’s and don’ts for loco pilots',
      'लोको पायलटों के लिए क्या करें और क्या न करें',
    ),
    (175, 294, 'Troubleshooting by fault message', 'दोष निवारण निर्देशिका'),
    (
      295,
      299,
      'Troubleshooting without a fault message',
      'बिना फ़ॉल्ट मैसेज के दोष निवारण',
    ),
  ];

  String query = '';
  List<TsdEntry>? _indexedCatalog;
  String? _indexedLocale;
  late List<TsdEntry> _pages;
  late TsdSearch _search;
  int? _downloadProgress;
  String? _downloadStatus;
  AppState get state => widget.state;

  Future<void> _downloadBook() async {
    final token = state.session?.token;
    if (token == null) return;
    final ids = _pages.expand((page) => page.imageIds).toSet();
    setState(() {
      _downloadProgress = 0;
      _downloadStatus = null;
    });
    try {
      await state.repository.downloadBookMedia(token, ids, (complete) {
        if (mounted) setState(() => _downloadProgress = complete);
      });
      if (mounted) {
        setState(
          () => _downloadStatus = state.label(
            'Available offline',
            'ऑफ़लाइन उपलब्ध',
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _downloadStatus = state.label(
            'Download interrupted. Tap to resume.',
            'डाउनलोड रुका। जारी रखने के लिए टैप करें।',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _downloadProgress = null);
    }
  }

  Widget _page(TsdEntry entry) => ListTile(
    title: Text(entry.title),
    subtitle: Text(
      state.label(
        'PDF page ${entry.directoryOrder}',
        'PDF पेज ${entry.directoryOrder}',
      ),
    ),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () => _openArticle(context, state, entry),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      if (!identical(_indexedCatalog, state.entries) ||
          _indexedLocale != state.locale) {
        _indexedCatalog = state.entries;
        _indexedLocale = state.locale;
        _pages = _illustratedPages(state, widget.book);
        _search = TsdSearch(_pages);
      }
      final pages = _pages;
      final groups = switch (widget.book) {
        IllustratedBook.abb => _abbGroups,
        IllustratedBook.underframe => _underframeGroups,
        IllustratedBook.quickTips => _quickTipsGroups,
        IllustratedBook.hindiManual => _hindiManualGroups,
      };
      final results = query.isEmpty ? null : _search.find(query, state.locale);
      return Scaffold(
        appBar: handbookAppBar(
          title: Text(widget.book.title(state.locale)),
          actions: [
            LanguageSwitch(state: state, dark: true),
            const SizedBox(width: 8),
          ],
        ),
        body: ReaderBody(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: state.label(
                      'Search parts or codes',
                      'पार्ट या कोड खोजें',
                    ),
                  ),
                  autocorrect: false,
                  onChanged: (value) => setState(() => query = value.trim()),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: state.refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      if (pages.isEmpty)
                        _CacheStatus(state: state)
                      else if (results != null)
                        if (results.isEmpty)
                          ListTile(
                            title: Text(
                              state.label(
                                'No matching equipment',
                                'मिलता उपकरण नहीं मिला',
                              ),
                            ),
                          )
                        else
                          for (final entry in results) _page(entry)
                      else ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Text(
                            state.label(
                              '${pages.length} PDF pages · Original diagrams',
                              '${pages.length} PDF पेज · मूल चित्र',
                            ),
                          ),
                        ),
                        if (widget.book.downloadsOnDemand)
                          ListTile(
                            leading: const Icon(
                              Icons.download_outlined,
                              color: linkInk,
                            ),
                            title: Text(
                              state.label(
                                'Download book for offline',
                                'ऑफ़लाइन पढ़ने के लिए किताब डाउनलोड करें',
                              ),
                            ),
                            subtitle: _downloadProgress == null
                                ? (_downloadStatus == null
                                      ? null
                                      : Text(_downloadStatus!))
                                : Text('$_downloadProgress / ${pages.length}'),
                            enabled: _downloadProgress == null,
                            onTap: _downloadBook,
                          ),
                        for (final (from, to, en, hi) in groups)
                          ExpansionTile(
                            key: PageStorageKey(from),
                            title: Text(state.label(en, hi)),
                            initiallyExpanded: from == groups[1].$1,
                            children: [
                              for (final entry in pages.where(
                                (entry) =>
                                    entry.directoryOrder >= from &&
                                    entry.directoryOrder <= to,
                              ))
                                _page(entry),
                            ],
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _IllustratedPageNavigation extends StatelessWidget {
  const _IllustratedPageNavigation({
    required this.state,
    required this.entry,
    required this.book,
  });
  final AppState state;
  final TsdEntry entry;
  final IllustratedBook book;

  @override
  Widget build(BuildContext context) {
    final pages = _illustratedPages(state, book);
    final index = pages.indexOf(entry);
    if (index < 0) return const SizedBox.shrink();
    void open(int index) => Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ArticleScreen(state: state, selected: pages[index]),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          OutlinedButton.icon(
            onPressed: index > 0 ? () => open(index - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            label: Text(state.label('Previous page', 'पिछला पेज')),
          ),
          OutlinedButton.icon(
            onPressed: index + 1 < pages.length ? () => open(index + 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            iconAlignment: IconAlignment.end,
            label: Text(state.label('Next page', 'अगला पेज')),
          ),
        ],
      ),
    );
  }
}

class _SectionBanner extends StatelessWidget {
  const _SectionBanner(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(color: headerInk),
    child: Stack(
      alignment: Alignment.bottomRight,
      children: [
        const SizedBox(
          width: 155,
          child: CatenaryStrip(height: 57, dark: true),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 90, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: paper,
                    fontWeight: FontWeight.w800,
                    height: 1.12,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const SizedBox(
                width: 64,
                height: 3,
                child: ColoredBox(color: amber),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FamilyTile extends StatelessWidget {
  const _FamilyTile({required this.state, required this.family});
  final AppState state;
  final String family;

  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: 54,
    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    leading: Icon(
      switch (family) {
        'three-phase' => Icons.monitor_heart_outlined,
        'conventional' => Icons.settings_outlined,
        _ => Icons.train_outlined,
      },
      size: 23,
      color: ink,
    ),
    title: Text(
      familyName(family, state.locale),
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
    ),
    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _FamilyScreen(state: state, family: family),
      ),
    ),
  );
}

class _CacheStatus extends StatelessWidget {
  const _CacheStatus({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch ((
      state.syncing,
      state.offline,
      state.entries.isNotEmpty,
    )) {
      (true, _, _) => (
        Icons.sync_rounded,
        state.label(
          'Downloading TSD for offline reading…',
          'ऑफ़लाइन पढ़ने के लिए TSD डाउनलोड हो रहा है…',
        ),
      ),
      (_, true, true) => (
        Icons.cloud_off_outlined,
        state.label(
          'Offline · Showing downloaded TSD',
          'ऑफ़लाइन · डाउनलोड किया गया TSD',
        ),
      ),
      (_, true, false) => (
        Icons.cloud_off_outlined,
        state.label(
          'Connect to download the TSD library.',
          'TSD डाउनलोड करने के लिए इंटरनेट से जुड़ें।',
        ),
      ),
      (_, _, true) => (
        Icons.offline_pin_outlined,
        state.label('Available offline', 'ऑफ़लाइन उपलब्ध'),
      ),
      _ => (
        Icons.info_outline,
        state.label('The library is empty.', 'निर्देशिका खाली है।'),
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: statusPaper,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Icon(icon, color: ink, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            if (state.offline && !state.syncing)
              TextButton(
                onPressed: state.refresh,
                child: Text(state.label('Retry', 'फिर कोशिश करें')),
              ),
          ],
        ),
      ),
    );
  }
}

class _FamilyScreen extends StatelessWidget {
  const _FamilyScreen({required this.state, required this.family});
  final AppState state;
  final String family;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      final entries = state.entries.where(
        (entry) =>
            !entry.inDirectory &&
            entry.family == family &&
            entry.locale == state.locale,
      );
      final sections = sectionIds.where(
        (section) => entries.any((entry) => entry.section == section),
      );
      return Scaffold(
        appBar: handbookAppBar(
          title: const Text(appName),
          actions: [
            LanguageSwitch(state: state, dark: true),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _SectionBanner(familyName(family, state.locale)),
              const SizedBox(height: 12),
              if (family == 'conventional')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: _NavigationTile(
                    label: 'WAG5 Book',
                    icon: Icons.menu_book_outlined,
                    primary: true,
                    compact: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Wag5BookScreen(state: state),
                      ),
                    ),
                  ),
                ),
              if (family == 'three-phase')
                for (final book in IllustratedBook.values.where(
                  (book) => !book.isEquipmentReference,
                ))
                  _IllustratedBookLink(state: state, book: book),
              if (state.entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _CacheStatus(state: state),
                )
              else
                for (final (index, section) in sections.indexed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _NavigationTile(
                      label: sectionName(section, state.locale),
                      icon: _sectionIcon(section),
                      primary: index == 0 && family != 'conventional',
                      compact: true,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) =>
                              family == 'three-phase' && section == 'faults'
                              ? _DetailedTroubleshootingScreen(state: state)
                              : _SectionScreen(
                                  state: state,
                                  family: family,
                                  section: section,
                                ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
}

String _faultGroupName(String group, String locale) => switch (group) {
  'without-number' => localized(
    locale,
    'Troubles without Fault Nos.',
    'बिना फ़ॉल्ट नंबर के दोष',
  ),
  'mcb' => localized(locale, 'MCBs Tripping', 'MCB ट्रिपिंग'),
  'running' => localized(locale, 'Running Faults', 'चलते समय के दोष'),
  'special' => localized(locale, 'Special Equipment', 'विशेष उपकरण'),
  _ => group,
};

class _DetailedTroubleshootingScreen extends StatelessWidget {
  const _DetailedTroubleshootingScreen({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      void openSearch(TsdSearchScope scope) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => _SearchScreen(state: state, scope: scope),
        ),
      );

      Widget groupTile(String group, IconData icon) => _NavigationTile(
        label: _faultGroupName(group, state.locale),
        icon: icon,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => _SectionScreen(
              state: state,
              family: 'three-phase',
              section: 'faults',
              faultGroup: group,
            ),
          ),
        ),
      );

      return Scaffold(
        appBar: handbookAppBar(
          title: const Text(appName),
          actions: [
            LanguageSwitch(state: state, dark: true),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _SectionBanner(sectionName('faults', state.locale)),
              Padding(
                padding: const EdgeInsets.all(16),
                child: _NavigationGrid(
                  children: [
                    _NavigationTile(
                      label: state.label(
                        'Search by Fault No.',
                        'फ़ॉल्ट नंबर से खोजें',
                      ),
                      icon: Icons.search_rounded,
                      primary: true,
                      onTap: () =>
                          openSearch(TsdSearchScope.threePhaseFaultNumber),
                    ),
                    groupTile('without-number', Icons.warning_amber_rounded),
                    groupTile('mcb', Icons.tune_rounded),
                    groupTile('running', Icons.train_outlined),
                    _NavigationTile(
                      label: state.label(
                        'Search by Fault Message',
                        'फ़ॉल्ट मैसेज से खोजें',
                      ),
                      icon: Icons.chat_bubble_outline_rounded,
                      onTap: () =>
                          openSearch(TsdSearchScope.threePhaseFaultMessage),
                    ),
                    groupTile('special', Icons.settings_outlined),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _NavigationGrid extends StatelessWidget {
  const _NavigationGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaledLabel = MediaQuery.textScalerOf(context).scale(16);
      final singleColumn = constraints.maxWidth < 300 || scaledLabel > 24;
      if (singleColumn) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: children,
        );
      }
      return Column(
        spacing: 10,
        children: [
          for (var index = 0; index < children.length; index += 2)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Expanded(child: children[index]),
                  Expanded(
                    child: index + 1 < children.length
                        ? children[index + 1]
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _NavigationTile extends StatelessWidget {
  const _NavigationTile({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
    this.compact = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: primary ? amber : paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: compact
          ? ListTile(
              minTileHeight: 52,
              leading: Icon(icon, size: 24, color: ink),
              title: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              trailing: const Icon(Icons.chevron_right_rounded, size: 20),
              onTap: onTap,
            )
          : InkWell(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 120),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 14,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 34, color: ink),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _SectionScreen extends StatelessWidget {
  const _SectionScreen({
    required this.state,
    required this.family,
    required this.section,
    this.faultGroup,
  });
  final AppState state;
  final String family, section;
  final String? faultGroup;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      final entries = _articlesForLanguage(
        state.entries.where(
          (entry) =>
              entry.family == family &&
              !entry.inDirectory &&
              (faultGroup == null
                  ? entry.section == section
                  : entry.faultGroups.contains(faultGroup)),
        ),
        state.locale,
      );
      return Scaffold(
        appBar: handbookAppBar(
          title: Text(
            faultGroup == null
                ? sectionName(section, state.locale)
                : _faultGroupName(faultGroup!, state.locale),
          ),
          actions: [
            LanguageSwitch(state: state),
            const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (family == 'three-phase' && section == 'equipment')
                for (final book in IllustratedBook.values.where(
                  (book) => book.isEquipmentReference,
                ))
                  _IllustratedBookLink(state: state, book: book),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Text(
                          state.label(
                            'No topics in English.',
                            'हिंदी में कोई विषय उपलब्ध नहीं है।',
                          ),
                        ),
                      )
                    : _EntryList(state: state, entries: entries),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _EntryList extends StatelessWidget {
  const _EntryList({
    required this.state,
    required this.entries,
    this.showFamily = false,
    this.codeFirst = false,
    this.showTestGroups = false,
    this.heading,
    this.icon,
    this.highlightFirst = false,
    this.groupQuiz = false,
    this.bookResults,
  });
  final AppState state;
  final List<TsdEntry> entries;
  final bool showFamily;
  final bool codeFirst;
  final bool showTestGroups;
  final String? heading;
  final IconData? icon;
  final bool highlightFirst, groupQuiz;
  final (Wag5Book, List<BookSlice>)? bookResults;

  @override
  Widget build(BuildContext context) {
    final tsdRows = entries.length + (heading == null ? 0 : 1);
    final book = bookResults;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: tsdRows + (book == null ? 0 : book.$2.length + 1),
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, position) {
        if (book != null && position >= tsdRows) {
          if (position == tsdRows) {
            return ColoredBox(
              color: statusPaper,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                child: Text(
                  book.$1.title +
                      state.label(' · Hindi source', ' · हिंदी मूल'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            );
          }
          return Wag5ResultTile(
            state: state,
            book: book.$1,
            slice: book.$2[position - tsdRows - 1],
          );
        }
        if (position == 0 && heading != null) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CatenaryStrip(height: 50),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    if (icon != null) Icon(icon, size: 23),
                    const SizedBox(width: 9),
                    Flexible(child: _DirectoryHeading(heading!)),
                  ],
                ),
              ),
            ],
          );
        }
        final index = position - (heading == null ? 0 : 1);
        final entry = entries[index];
        final details = [
          if (!codeFirst && entry.code.isNotEmpty) entry.code,
          if (showFamily)
            entry.inDirectory
                ? state.label('Three Phase Directory', 'तीन फेज़ निर्देशिका')
                : familyName(entry.family, state.locale),
        ];
        final tile = ListTile(
          minTileHeight: 50,
          tileColor: highlightFirst && index == 0 ? amber : null,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          leading: codeFirst || showFamily || groupQuiz
              ? Icon(
                  codeFirst
                      ? Icons.warning_amber_rounded
                      : entry.quiz != null
                      ? Icons.help_outline_rounded
                      : _sectionIcon(entry.section),
                  color: codeFirst ? const Color(0xFF9D5A10) : ink,
                )
              : null,
          title: codeFirst
              ? FaultCode(entry.code)
              : Text(
                  entry.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    height: 1.25,
                  ),
                ),
          subtitle: codeFirst
              ? Text(entry.title)
              : details.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(details.join('  ·  ')),
                ),
          trailing: const Icon(Icons.chevron_right_rounded, size: 21),
          onTap: () => _openArticle(context, state, entry),
        );
        if (groupQuiz &&
            (index == 0 ||
                (entries[index - 1].quiz == null) != (entry.quiz == null))) {
          final quiz = entry.quiz != null;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: hairline.withAlpha(100),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 6,
                  ),
                  child: Text(
                    quiz
                        ? state.label('Quiz Questions', 'क्विज़ के सवाल')
                        : state.label(
                            'Technical Documents',
                            'तकनीकी दस्तावेज़',
                          ),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              tile,
            ],
          );
        }
        if (!showTestGroups || index != 5) return tile;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                state.label(
                  'Checks at various occasions',
                  'अलग-अलग मौकों पर जाँच',
                ),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            tile,
          ],
        );
      },
    );
  }
}

typedef _ReaderSearchResults = (List<TsdEntry>, List<BookSlice>);

class _SearchScreen extends StatefulWidget {
  const _SearchScreen({
    required this.state,
    this.scope = TsdSearchScope.library,
  });
  final AppState state;
  final TsdSearchScope scope;

  @override
  State<_SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<_SearchScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  String _term = '';
  (TsdSearch, String, String, TsdSearchScope, Wag5Book?)? _request;
  Future<_ReaderSearchResults>? _results;
  AppState get state => widget.state;

  static _ReaderSearchResults _find(
    (TsdSearch, String, String, TsdSearchScope, Wag5Book?) request,
  ) => (
    request.$1.find(request.$2, request.$3, scope: request.$4),
    request.$5?.find(request.$2) ?? const [],
  );

  Future<_ReaderSearchResults> _search(Wag5Book? book) {
    final request = (state.search, _term, state.locale, widget.scope, book);
    if (request != _request) {
      _request = request;
      _results = compute(_find, request);
    }
    return _results!;
  }

  void _update(String text) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 180),
      () => setState(() => _term = text.trim()),
    );
  }

  void _clear() {
    _query.clear();
    _debounce?.cancel();
    setState(() => _term = '');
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
      final book = widget.scope == TsdSearchScope.library ? state.wag5 : null;
      final (title, field, hint) = switch (widget.scope) {
        TsdSearchScope.library => (
          state.label('Search TSD', 'TSD खोजें'),
          state.label('Fault code or topic', 'फ़ॉल्ट कोड या विषय'),
          state.label(
            'Enter a fault code, equipment name or topic',
            'फ़ॉल्ट कोड, उपकरण का नाम या विषय दर्ज करें',
          ),
        ),
        TsdSearchScope.threePhaseFaultNumber ||
        TsdSearchScope.directoryFaultNumber => (
          state.label('Search by Fault No.', 'फ़ॉल्ट नंबर से खोजें'),
          state.label('Fault number', 'फ़ॉल्ट नंबर'),
          state.label(
            'Enter a 3 Phase fault number, e.g. F0101 P1',
            '3 फेज़ का फ़ॉल्ट नंबर दर्ज करें, जैसे F0101 P1',
          ),
        ),
        TsdSearchScope.threePhaseFaultMessage ||
        TsdSearchScope.directoryFault => (
          state.label('Search by Fault Message', 'फ़ॉल्ट मैसेज से खोजें'),
          state.label('Fault message', 'फ़ॉल्ट मैसेज'),
          state.label(
            'Enter part of the 3 Phase fault message',
            '3 फेज़ के फ़ॉल्ट मैसेज का कुछ हिस्सा दर्ज करें',
          ),
        ),
        TsdSearchScope.directory => (
          state.label('Search Directory', 'निर्देशिका खोजें'),
          state.label(
            'Fault, topic or quiz question',
            'फ़ॉल्ट, विषय या क्विज़ का सवाल',
          ),
          state.label(
            'Search all Three Phase Directory content',
            'तीन फेज़ निर्देशिका की पूरी सामग्री खोजें',
          ),
        ),
        TsdSearchScope.directoryTopics => (
          state.label('Topicwise', 'विषय के अनुसार'),
          state.label('Test or instruction', 'जाँच या निर्देश'),
          state.label(
            'Search tests and operating instructions',
            'जाँच और संचालन निर्देश खोजें',
          ),
        ),
        TsdSearchScope.directoryImages => (
          state.label('Circuits & Locations', 'सर्किट और स्थान'),
          state.label('Circuit or equipment', 'सर्किट या उपकरण'),
          state.label(
            'Search circuit diagrams and equipment locations',
            'सर्किट और उपकरण के डायग्राम खोजें',
          ),
        ),
      };
      final browseEntries =
          _term.isEmpty &&
              widget.scope.inDirectory &&
              widget.scope != TsdSearchScope.directory
          ? state.entries
                .where((entry) => widget.scope.includes(entry, state.locale))
                .toList()
          : const <TsdEntry>[];
      if (browseEntries.isNotEmpty && widget.scope.byNumber) {
        browseEntries.sort((left, right) => left.code.compareTo(right.code));
      }
      return Scaffold(
        appBar: handbookAppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (widget.scope != TsdSearchScope.library)
                Text(
                  familyName('three-phase', state.locale),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
            ],
          ),
          actions: [
            LanguageSwitch(state: state, dark: true),
            const SizedBox(width: 12),
          ],
        ),
        body: ReaderBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: TextField(
                  controller: _query,
                  autocorrect: !widget.scope.byNumber,
                  style: widget.scope.byNumber
                      ? const TextStyle(fontFamily: 'monospace', fontSize: 16)
                      : null,
                  textInputAction: TextInputAction.search,
                  onChanged: _update,
                  onSubmitted: (value) {
                    _debounce?.cancel();
                    setState(() => _term = value.trim());
                  },
                  decoration: InputDecoration(
                    hintText: field,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: IconButton(
                      tooltip: state.label('Clear search', 'खोज साफ़ करें'),
                      icon: const Icon(Icons.close),
                      onPressed: _clear,
                    ),
                  ),
                ),
              ),
              if (state.entries.isEmpty && book == null)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: _CacheStatus(state: state),
                )
              else if (browseEntries.isNotEmpty)
                Expanded(
                  child: _EntryList(
                    state: state,
                    entries: browseEntries,
                    codeFirst: widget.scope.byNumber,
                  ),
                )
              else if (_term.isEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Text(hint),
                  ),
                )
              else
                Expanded(
                  child: FutureBuilder<_ReaderSearchResults>(
                    future: _search(book),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Align(
                          alignment: Alignment.topCenter,
                          child: LinearProgressIndicator(),
                        );
                      }
                      final (results, bookMatches) =
                          snapshot.data ??
                          (const <TsdEntry>[], const <BookSlice>[]);
                      final total = results.length + bookMatches.length;
                      if (total > 0) {
                        final groupQuiz =
                            widget.scope == TsdSearchScope.directory &&
                            results.any((entry) => entry.quiz != null);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                              child: Text(
                                state.label(
                                  'Results ($total)',
                                  'नतीजे ($total)',
                                ),
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                            Expanded(
                              child: _EntryList(
                                state: state,
                                entries: groupQuiz
                                    ? [
                                        ...results.where(
                                          (entry) => entry.quiz == null,
                                        ),
                                        ...results.where(
                                          (entry) => entry.quiz != null,
                                        ),
                                      ]
                                    : results,
                                showFamily:
                                    widget.scope == TsdSearchScope.library,
                                codeFirst: widget.scope.byNumber,
                                groupQuiz: groupQuiz,
                                bookResults:
                                    book != null && bookMatches.isNotEmpty
                                    ? (book, bookMatches)
                                    : null,
                              ),
                            ),
                          ],
                        );
                      }
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircleAvatar(
                              radius: 32,
                              backgroundColor: statusPaper,
                              child: Icon(
                                Icons.search_rounded,
                                color: ink,
                                size: 34,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              state.label(
                                'No matching topics',
                                'कोई मिलता-जुलता विषय नहीं मिला',
                              ),
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _clear,
                              child: Text(
                                state.label('Clear search', 'खोज साफ़ करें'),
                              ),
                            ),
                          ],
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

class ArticleScreen extends StatelessWidget {
  const ArticleScreen({super.key, required this.state, required this.selected});
  final AppState state;
  final TsdEntry selected;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, child) {
      final entry = state.entries
          .where(
            (entry) =>
                entry.articleKey == selected.articleKey &&
                entry.locale ==
                    (selected.inDirectory && selected.illustratedBook == null
                        ? selected.locale
                        : state.locale),
          )
          .firstOrNull;
      if (entry == null) {
        return Scaffold(
          appBar: contentAppBar(
            title: state.label('TSD Article', 'TSD लेख'),
            actions: [
              LanguageSwitch(state: state),
              const SizedBox(width: 12),
            ],
          ),
          body: Center(
            child: Text(
              state.label(
                'This topic is unavailable in English.',
                'यह विषय हिंदी में उपलब्ध नहीं है।',
              ),
            ),
          ),
        );
      }
      final book = entry.illustratedBook;
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: contentAppBar(
          title:
              book?.title(state.locale) ??
              state.label('TSD Article', 'TSD लेख'),
          actions: [
            if (!entry.inDirectory || book != null) ...[
              LanguageSwitch(state: state),
              const SizedBox(width: 12),
            ],
          ],
        ),
        body: ReaderBody(
          child: ListView(
            key: ValueKey(entry.id),
            padding: readerInset,
            children: [
              ContentHeading(
                title: entry.title,
                contextLabel: familyName(entry.family, state.locale),
                badge: entry.code.isEmpty
                    ? null
                    : FaultCode(entry.code, stamp: true),
              ),
              if (entry.source.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                ContentCallout(
                  icon: Icons.book_outlined,
                  label: state.label('Source', 'स्रोत'),
                  text: entry.source,
                ),
              ],
              const SizedBox(height: 14),
              SelectionArea(
                child: Html(
                  data: entry.html,
                  style: _articleStyles(),
                  extensions: [
                    _ScrollableArticleTable(
                      scrollHint: state.label(
                        'Swipe to see more columns',
                        'बाकी कॉलम देखने के लिए बाएँ स्वाइप करें',
                      ),
                    ),
                    TagExtension(
                      tagsToExtend: {'img'},
                      builder: (extension) {
                        final source = extension.attributes['src'] ?? '';
                        return _DiagramImage(
                          key: ValueKey(source),
                          state: state,
                          source: source,
                          alt: extension.attributes['alt'] ?? '',
                        );
                      },
                    ),
                  ],
                  onLinkTap: (url, attributes, element) {
                    if (url != null && url.startsWith('media/')) {
                      _showDiagram(context, state, url);
                    } else if (url != null && url.startsWith('article/')) {
                      final id = Uri.decodeComponent(url.substring(8));
                      final target = state.entries
                          .where((entry) => entry.id == id)
                          .firstOrNull;
                      if (target != null) _openArticle(context, state, target);
                    }
                  },
                ),
              ),
              if (book != null)
                _IllustratedPageNavigation(
                  state: state,
                  entry: entry,
                  book: book,
                ),
            ],
          ),
        ),
      );
    },
  );
}

Map<String, Style> _articleStyles() => {
  'body': Style(
    margin: Margins.zero,
    padding: HtmlPaddings.zero,
    fontFamily: readerFont,
    fontFamilyFallback: readerFallback,
    fontSize: FontSize(readerBodySize),
    lineHeight: const LineHeight(readerBodyHeight),
    color: readerBodyColor,
  ),
  'p': Style(margin: Margins.only(top: 0, bottom: 10)),
  for (final (tag, size) in [
    ('h1', 20.5),
    ('h2', 19.0),
    ('h3', 17.0),
    ('h4', 16.0),
    ('h5', 15.5),
  ])
    tag: Style(
      color: tag == 'h3' ? linkInk : headerInk,
      fontSize: FontSize(size),
      lineHeight: const LineHeight(1.32),
      fontWeight: FontWeight.w700,
      margin: Margins.only(top: 14, bottom: 6),
    ),
  'ul': Style(margin: Margins.only(top: 4, bottom: 12)),
  'ol': Style(margin: Margins.only(top: 4, bottom: 12)),
  'li': Style(margin: Margins.only(bottom: 6)),
  'dt': Style(fontWeight: FontWeight.w700),
  'a': Style(color: linkInk, textDecorationColor: linkInk),
  'blockquote': Style(
    backgroundColor: statusPaper,
    padding: HtmlPaddings.all(12),
    margin: Margins.only(top: 6, bottom: 10),
  ),
  'table': Style(
    margin: Margins.only(top: 8, bottom: 12),
    fontSize: FontSize(13.2),
    lineHeight: const LineHeight(1.42),
    fontWeight: FontWeight.w400,
    color: readerBodyColor,
  ),
  'th': Style(
    backgroundColor: statusPaper,
    border: Border.all(color: hairline, width: 0.6),
    padding: HtmlPaddings.all(8),
    fontWeight: FontWeight.w700,
  ),
  'td': Style(
    border: Border.all(color: hairline, width: 0.6),
    padding: HtmlPaddings.all(8),
  ),
};

class _ScrollableArticleTable extends TableHtmlExtension {
  const _ScrollableArticleTable({required this.scrollHint});
  final String scrollHint;

  @override
  InlineSpan build(ExtensionContext context) {
    final span = super.build(context);
    final element = context.element;
    if (element == null ||
        element.localName != 'table' ||
        span is! WidgetSpan) {
      return span;
    }
    var columns = 0;
    for (final row in element.querySelectorAll('tr')) {
      final count = row.children.fold(0, (total, cell) {
        if (cell.localName != 'th' && cell.localName != 'td') return total;
        return total + (int.tryParse(cell.attributes['colspan'] ?? '') ?? 1);
      });
      if (count > columns) columns = count;
    }
    return WidgetSpan(
      child: ContentTable(
        minimumWidth: columns * 96.0,
        scrollHint: scrollHint,
        builder: (_) => span.child,
      ),
    );
  }
}

void _showDiagram(
  BuildContext context,
  AppState state,
  String source, {
  String alt = '',
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DiagramViewer(
        locale: state.locale,
        image: _DiagramImage(
          state: state,
          source: source,
          alt: alt,
          zoom: false,
        ),
      ),
    ),
  );
}

class _DiagramImage extends StatefulWidget {
  const _DiagramImage({
    super.key,
    required this.state,
    required this.source,
    required this.alt,
    this.zoom = true,
  });
  final AppState state;
  final String source, alt;
  final bool zoom;

  @override
  State<_DiagramImage> createState() => _DiagramImageState();
}

class _DiagramImageState extends State<_DiagramImage> {
  late final Future<Uint8List?> _bytes = widget.source.startsWith('media/')
      ? widget.state.repository.media(
          widget.source.substring(6),
          token: widget.state.session?.token,
        )
      : Future<Uint8List?>.value(null);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _bytes,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      final bytes = snapshot.data;
      if (bytes == null) {
        return Text(
          widget.state.label('Diagram unavailable.', 'आरेख उपलब्ध नहीं है।'),
        );
      }
      final image = Image.memory(
        bytes,
        fit: BoxFit.contain,
        semanticLabel: widget.alt.isEmpty
            ? widget.state.label('Diagram', 'आरेख')
            : widget.alt,
        errorBuilder: (context, error, stack) => Text(
          widget.state.label('Diagram unavailable.', 'आरेख उपलब्ध नहीं है।'),
        ),
      );
      return widget.zoom
          ? Tooltip(
              message: widget.state.label(
                'Open zoomable diagram',
                'ज़ूम वाला चित्र खोलें',
              ),
              child: InkWell(
                onTap: () => _showDiagram(
                  context,
                  widget.state,
                  widget.source,
                  alt: widget.alt,
                ),
                child: Stack(
                  children: [
                    image,
                    const PositionedDirectional(
                      end: 8,
                      top: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.zoom_in_rounded,
                            color: linkInk,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : image;
    },
  );
}

class _ProfileScreen extends StatefulWidget {
  const _ProfileScreen({required this.state});
  final AppState state;

  @override
  State<_ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<_ProfileScreen> {
  AppState get state => widget.state;
  late final _name = TextEditingController(text: state.session?.account.name);
  late final _cmsId = TextEditingController(text: state.session?.account.cmsId);
  bool _busy = false;
  String? _status;

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await state.updateProfile(_name.text.trim(), _cmsId.text.trim());
      if (mounted) {
        setState(
          () => _status = state.label('Profile saved.', 'प्रोफ़ाइल सेव हो गई।'),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _status = state.errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _cmsId.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: handbookAppBar(title: Text(state.label('Profile', 'प्रोफ़ाइल'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Text(
            state.label('Name', 'नाम'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _name,
            maxLength: 120,
            enabled: !_busy,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: state.label('Enter your name', 'अपना नाम दर्ज करें'),
              prefixIcon: const Icon(Icons.person_outline_rounded),
              counterText: '',
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'CMS ID',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _cmsId,
            maxLength: 40,
            enabled: !_busy,
            decoration: InputDecoration(
              hintText: state.label(
                'Enter your CMS ID',
                'अपनी CMS ID दर्ज करें',
              ),
              prefixIcon: const Icon(Icons.badge_outlined),
              counterText: '',
            ),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(state.label('Save profile', 'प्रोफ़ाइल सेव करें')),
          ),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_status!),
            ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _busy ? null : state.logout,
            child: Text(state.label('Sign out', 'लॉग आउट करें')),
          ),
        ],
      ),
    ),
  );
}
