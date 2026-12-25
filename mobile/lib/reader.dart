import 'dart:async';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_html_table/flutter_html_table.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' show parseFragment;

import 'content_reader.dart';
import 'design.dart';
import 'diagram_viewer.dart';
import 'directory_quiz.dart';
import 'state.dart';
import 'tsd.dart';
import 'wag5.dart';
import 'wag5_reader.dart';

part 'topic_reader.dart';
part 'chapter_reader.dart';
part 'traffic_reader.dart';
part 'conventional_reader.dart';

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

void _openArticle(
  BuildContext context,
  AppState state,
  TsdEntry entry, {
  String query = '',
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) =>
          ArticleScreen(state: state, selected: entry, query: query),
    ),
  );
}

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.state});
  final AppState state;
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _tab = 0;
  final _visited = {0};
  final _searchFocus = FocusNode();
  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  void _select(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (index == 1) _searchFocus.requestFocus();
    setState(() {
      _tab = index;
      _visited.add(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final screens = [
      _Home(
        state: state,
        onSearch: () => _select(1),
        onBooks: () => _select(2),
      ),
      _SearchScreen(state: state, focus: _searchFocus),
      _BookShelf(state: state),
      _ProfileScreen(state: state),
    ];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _select(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: IndexedStack(
          index: _tab,
          children: [
            for (final (index, screen) in screens.indexed)
              TickerMode(
                enabled: _tab == index,
                child: _visited.contains(index)
                    ? screen
                    : const SizedBox.shrink(),
              ),
          ],
        ),
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: hairline)),
                ),
                child: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _select,
                  animationDuration: const Duration(milliseconds: 260),
                  destinations: [
                    for (final (label, icon, selected) in [
                      (
                        state.label('Home', 'होम'),
                        Icons.home_outlined,
                        Icons.home_rounded,
                      ),
                      (
                        state.label('Search', 'खोजें'),
                        Icons.search_rounded,
                        Icons.search_rounded,
                      ),
                      (
                        state.label('Books', 'किताबें'),
                        Icons.auto_stories_outlined,
                        Icons.auto_stories_rounded,
                      ),
                      (
                        state.label('Profile', 'प्रोफ़ाइल'),
                        Icons.person_outline_rounded,
                        Icons.person_rounded,
                      ),
                    ])
                      NavigationDestination(
                        icon: Icon(icon, color: outline),
                        selectedIcon: Icon(selected, color: linkInk),
                        label: label,
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Home extends StatelessWidget {
  const _Home({
    required this.state,
    required this.onSearch,
    required this.onBooks,
  });
  final AppState state;
  final VoidCallback onSearch, onBooks;
  @override
  Widget build(BuildContext context) {
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkSystemUi,
      child: Scaffold(
        backgroundColor: headerInk,
        body: SafeArea(
          bottom: false,
          child: ColoredBox(
            color: paper,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: RefreshIndicator(
                  onRefresh: state.refresh,
                  child: ListView(
                    padding: EdgeInsets.zero,
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      RailHeader(state: state),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xff0a1c3b),
                              Color(0xff0a1c3b),
                              paper,
                              paper,
                            ],
                            stops: [0, .45, .45, 1],
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        child: Material(
                          elevation: 5,
                          shadowColor: const Color(0x33142850),
                          borderRadius: radius,
                          color: Colors.white,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onSearch,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.search_rounded,
                                    color: linkInk,
                                    size: 24,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      state.label(
                                        'Search by fault code or topic',
                                        'फ़ॉल्ट कोड या विषय खोजें',
                                      ),
                                      style: labelStyle.copyWith(
                                        color: outline,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    color: linkInk,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    state.label('Locomotives', 'लोकोमोटिव'),
                                    style: sectionStyle,
                                  ),
                                ),
                                TextButton(
                                  onPressed: onBooks,
                                  child: Text(
                                    state.label('All books', 'सभी किताबें'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            for (final (index, family)
                                in familyIds.indexed) ...[
                              ActionRow(
                                title: familyName(family, state.locale),
                                leading: IconBlock(
                                  [
                                    Icons.bolt_rounded,
                                    Icons.train_outlined,
                                    Icons.directions_railway_outlined,
                                  ][index],
                                  tone: [linkInk, mint, violet][index],
                                  size: 46,
                                ),
                                detail: state.label(
                                  [
                                    'Faults, circuits and manuals',
                                    'WAG5 and troubleshooting',
                                    'Electric multiple units',
                                  ][index],
                                  [
                                    'फ़ॉल्ट, सर्किट और पुस्तिकाएँ',
                                    'WAG5 और दोष निवारण',
                                    'इलेक्ट्रिक मल्टीपल यूनिट',
                                  ][index],
                                ),
                                onTap: () => open(
                                  _FamilyScreen(state: state, family: family),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            const SizedBox(height: 10),
                            _TrafficLink(state: state),
                            const SizedBox(height: 22),
                            Text(
                              state.label(
                                'Three Phase tools',
                                'तीन फेज़ के टूल',
                              ),
                              style: sectionStyle,
                            ),
                            const SizedBox(height: 12),
                            ActionRow(
                              title: state.label(
                                'Three Phase Troubleshooting Directory',
                                'तीन फेज़ दोष निवारण निर्देशिका',
                              ),
                              leading: const IconBlock(
                                Icons.folder_copy_outlined,
                                tone: coral,
                              ),
                              onTap: () => open(_DirectoryMenu(state: state)),
                            ),
                            const SizedBox(height: 10),
                            _NavigationGrid(
                              children: [
                                _NavigationTile(
                                  label: state.label(
                                    'Search by Fault No.',
                                    'फ़ॉल्ट नंबर से खोजें',
                                  ),
                                  primary: true,
                                  icon: Icons.tag_rounded,
                                  onTap: () => open(
                                    _SearchScreen(
                                      state: state,
                                      scope:
                                          TsdSearchScope.threePhaseFaultNumber,
                                    ),
                                  ),
                                ),
                                _NavigationTile(
                                  label: state.label('Quiz', 'क्विज़'),
                                  icon: Icons.quiz_outlined,
                                  onTap: () =>
                                      open(DirectoryQuizScreen(state: state)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _CacheStatus(state: state),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookShelf extends StatelessWidget {
  const _BookShelf({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: handbookAppBar(
      title: Padding(
        padding: const EdgeInsets.only(left: 14),
        child: Text(state.label('Books', 'किताबें')),
      ),
      actions: [
        LanguageSwitch(state: state),
        const SizedBox(width: 14),
      ],
    ),
    body: ReaderBody(
      child: RefreshIndicator(
        onRefresh: state.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 18),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                familyName('three-phase', state.locale),
                style: sectionStyle,
              ),
            ),
            for (final book in [
              IllustratedBook.quickTips,
              IllustratedBook.hindiManual,
              IllustratedBook.mcbReset,
              IllustratedBook.abb,
              IllustratedBook.underframe,
            ])
              _IllustratedBookLink(state: state, book: book),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 12),
              child: Text(
                familyName('conventional', state.locale),
                style: sectionStyle,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _conventionalBooks(context, state),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
              child: _TrafficLink(state: state),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _wag5Link(BuildContext context, AppState state) => ActionRow(
  title: 'WAG5 Book',
  detail: state.label('Hindi source', 'हिंदी मूल'),
  leading: const _Cover(Icons.train_outlined, headerInk),
  onTap: () => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => Wag5BookScreen(state: state)),
  ),
);

class _Cover extends StatelessWidget {
  const _Cover(this.icon, this.tone);
  final IconData icon;
  final Color tone;
  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 62,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(tone, Colors.white, .14)!, tone],
      ),
      borderRadius: const BorderRadius.horizontal(
        left: Radius.circular(4),
        right: Radius.circular(9),
      ),
    ),
    child: Stack(
      children: [
        const Positioned(
          top: 0,
          bottom: 0,
          left: 5,
          child: VerticalDivider(color: Colors.white30, width: 1),
        ),
        Center(child: Icon(icon, color: Colors.white, size: 24)),
        const Positioned(
          bottom: 7,
          left: 14,
          right: 11,
          child: Divider(height: 1, color: Colors.white60),
        ),
      ],
    ),
  );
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
              (book) =>
                  !book.isEquipmentReference &&
                  (book != IllustratedBook.mcbReset ||
                      _illustratedPages(state, book).isNotEmpty),
            ))
              tile(
                book.en,
                book.hi,
                book == IllustratedBook.mcbReset
                    ? Icons.toggle_on_outlined
                    : book == IllustratedBook.quickTips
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
          title: const Text(
            appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            LanguageSwitch(state: state),
            const SizedBox(width: 12),
          ],
        ),
        body: ReaderBody(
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
        body: ReaderBody(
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
  Widget build(BuildContext context) {
    final items = _illustratedPages(state, book);
    final count = items.length;
    if (book == IllustratedBook.mcbReset && count == 0) {
      return const SizedBox.shrink();
    }
    final topics = items.firstOrNull?.isBookTopic == true;
    final chapters = items
        .map((e) => e.manualChapter)
        .whereType<int>()
        .toSet()
        .length;
    final (icon, tone) = switch (book) {
      IllustratedBook.abb => (Icons.location_on_outlined, mint),
      IllustratedBook.underframe => (Icons.fact_check_outlined, coral),
      IllustratedBook.quickTips => (Icons.bolt_rounded, linkInk),
      IllustratedBook.hindiManual => (Icons.auto_stories_outlined, violet),
      IllustratedBook.mcbReset => (Icons.toggle_on_outlined, mint),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ActionRow(
        title: book.title(state.locale),
        leading: _Cover(icon, tone),
        detail: count == 0
            ? null
            : book == IllustratedBook.mcbReset
            ? state.label(
                'Circuit breakers · Illustrated guide',
                'सर्किट ब्रेकर · सचित्र गाइड',
              )
            : chapters > 0
            ? state.label(
                '$chapters chapters · Fault directory',
                '$chapters अध्याय · दोष निवारण',
              )
            : topics
            ? state.label('$count topics · Illustrated', '$count विषय · सचित्र')
            : state.label('$count pages · Illustrated', '$count पेज · सचित्र'),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => _IllustratedBookScreen(state: state, book: book),
          ),
        ),
      ),
    );
  }
}

List<TsdEntry> _illustratedPages(AppState state, IllustratedBook book) =>
    state.entries
        .where(
          (entry) =>
              entry.illustratedBook == book && entry.locale == state.locale,
        )
        .toList()
      ..sort((a, b) {
        final page = a.directoryOrder.compareTo(b.directoryOrder);
        return page != 0 ? page : a.articleKey.compareTo(b.articleKey);
      });

class _IllustratedBookScreen extends StatefulWidget {
  const _IllustratedBookScreen({required this.state, required this.book});
  final AppState state;
  final IllustratedBook book;

  @override
  State<_IllustratedBookScreen> createState() => _IllustratedBookScreenState();
}

class _IllustratedBookScreenState extends State<_IllustratedBookScreen> {
  final _input = TextEditingController();
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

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
  int _downloadCount = 0;
  int? _downloadProgress;
  String? _downloadStatus;
  AppState get state => widget.state;

  Future<void> _downloadBook() async {
    final token = state.session?.token;
    if (token == null) return;
    final ids = _pages.expand((page) => page.imageIds).toSet();
    setState(() {
      _downloadCount = ids.length;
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
      if (widget.book == IllustratedBook.mcbReset && pages.isNotEmpty) {
        return ArticleScreen(state: state, selected: pages.first);
      }
      if (pages.any((e) => e.isBookTopic)) {
        return _TopicLibrary(
          state: state,
          book: widget.book,
          pages: pages.where((e) => e.isBookTopic).toList(),
          search: _search,
          progress: _downloadProgress,
          total: _downloadCount,
          status: _downloadStatus,
          download: _downloadBook,
        );
      }
      final groups = switch (widget.book) {
        IllustratedBook.abb => _abbGroups,
        IllustratedBook.underframe => _underframeGroups,
        IllustratedBook.quickTips => _quickTipsGroups,
        IllustratedBook.hindiManual => _hindiManualGroups,
        IllustratedBook.mcbReset => const <(int, int, String, String)>[],
      };
      final results = query.isEmpty ? null : _search.find(query, state.locale);
      return Scaffold(
        appBar: handbookAppBar(
          title: Text(
            widget.book.title(state.locale),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            LanguageSwitch(state: state),
            const SizedBox(width: 8),
          ],
        ),
        body: ReaderBody(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: TextField(
                  controller: _input,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: state.label(
                              'Clear search',
                              'खोज साफ़ करें',
                            ),
                            onPressed: () {
                              _input.clear();
                              setState(() => query = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: state.label(
                      'Search this book',
                      'किताब में खोजें',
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
                        if (state.syncing ||
                            state.offline ||
                            state.entries.isEmpty)
                          _CacheStatus(state: state)
                        else
                          Center(
                            child: Text(
                              state.label(
                                'This book has no pages yet.',
                                'इस किताब में अभी कोई पेज नहीं है।',
                              ),
                            ),
                          )
                      else if (results != null)
                        if (results.isEmpty)
                          ListTile(
                            title: Text(
                              state.label(
                                'No matching pages',
                                'मिलता-जुलता पेज नहीं मिला',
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
                        if (widget.book.downloadsOnDemand) ...[
                          Material(
                            color: statusPaper,
                            borderRadius: radius,
                            child: ListTile(
                              shape: const RoundedRectangleBorder(
                                borderRadius: radius,
                              ),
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
                                  : Text(
                                      '$_downloadProgress / $_downloadCount',
                                    ),
                              enabled: _downloadProgress == null,
                              onTap: _downloadBook,
                            ),
                          ),
                          if (_downloadProgress != null)
                            LinearProgressIndicator(
                              value: _downloadProgress! / _downloadCount,
                            ),
                        ],
                        for (final (from, to, en, hi) in groups)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: ExpansionTile(
                              key: PageStorageKey(from),
                              subtitle: Text(
                                'PDF  $from–$to',
                                style: smallStyle,
                              ),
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
    final pages = _illustratedPages(
      state,
      book,
    ).where((p) => p.isBookTopic == entry.isBookTopic).toList();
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
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 6,
        children: [
          OutlinedButton.icon(
            onPressed: index > 0 ? () => open(index - 1) : null,
            icon: const Icon(Icons.chevron_left_rounded),
            label: Text(
              entry.isBookTopic
                  ? state.label('Previous topic', 'पिछला विषय')
                  : state.label('Previous page', 'पिछला पेज'),
            ),
          ),
          FilledButton.icon(
            onPressed: index + 1 < pages.length ? () => open(index + 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
            iconAlignment: IconAlignment.end,
            label: Text(
              entry.isBookTopic
                  ? state.label('Next topic', 'अगला विषय')
                  : state.label('Next page', 'अगला पेज'),
            ),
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 22, 18, 4),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: sectionStyle.copyWith(
          fontSize: 25,
          height: 1.3,
          letterSpacing: -.65,
        ),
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
        state.label(
          'Catalog saved on this device',
          'कैटलॉग इस डिवाइस पर सेव है',
        ),
      ),
      _ => (
        Icons.info_outline,
        state.label('The library is empty.', 'निर्देशिका खाली है।'),
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: state.offline ? statusPaper : successBg,
        borderRadius: radius,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            state.syncing
                ? const RailLoader(size: 18)
                : Icon(icon, color: state.offline ? linkInk : mint, size: 18),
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
            entry.conventionalChapter == null &&
            entry.locale == state.locale,
      );
      final sections = sectionIds.where(
        (section) => entries.any((entry) => entry.section == section),
      );
      return Scaffold(
        appBar: handbookAppBar(
          title: const Text(
            appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            LanguageSwitch(state: state),
            const SizedBox(width: 12),
          ],
        ),
        body: ReaderBody(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _SectionBanner(familyName(family, state.locale)),
              const SizedBox(height: 12),
              if (family == 'conventional')
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _conventionalBooks(context, state),
                ),
              if (family == 'three-phase')
                for (final book in IllustratedBook.values.where(
                  (book) => !book.isEquipmentReference,
                ))
                  _IllustratedBookLink(state: state, book: book),
              const SizedBox(height: 16),
              if (family == 'three-phase')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: _NavigationTile(
                    label: state.label(
                      'Search by Fault No.',
                      'फ़ॉल्ट नंबर से खोजें',
                    ),
                    icon: Icons.tag_rounded,
                    primary: true,
                    compact: true,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => _SearchScreen(
                          state: state,
                          scope: TsdSearchScope.threePhaseFaultNumber,
                        ),
                      ),
                    ),
                  ),
                ),
              if (state.entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: _CacheStatus(state: state),
                )
              else
                for (final section in sections)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: _NavigationTile(
                      label: sectionName(section, state.locale),
                      icon: _sectionIcon(section),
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
          title: const Text(
            appName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            LanguageSwitch(state: state),
            const SizedBox(width: 12),
          ],
        ),
        body: ReaderBody(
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
    if (compact) {
      return ActionRow(
        title: label,
        leading: IconBlock(icon, tone: primary ? linkInk : mint),
        onTap: onTap,
        accent: primary,
      );
    }
    return DecoratedBox(
      decoration: panel,
      child: Material(
        color: primary ? linkInk : Colors.white,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconBlock(
                      icon,
                      tone: primary ? Colors.white : linkInk,
                      size: 38,
                    ),
                    const Spacer(),
                    Icon(
                      Icons.north_east_rounded,
                      color: primary ? Colors.white70 : outline,
                      size: 17,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  label,
                  style: labelStyle.copyWith(
                    color: primary ? Colors.white : ink,
                  ),
                ),
              ],
            ),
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
        body: ReaderBody(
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
    this.query = '',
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
  final String query;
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
      separatorBuilder: (context, index) => const SizedBox(height: 9),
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
          if (showFamily || entry.isBookTopic)
            entry.illustratedBook?.title(state.locale) ??
                (entry.inDirectory
                    ? state.label(
                        'Three Phase Directory',
                        'तीन फेज़ निर्देशिका',
                      )
                    : familyName(entry.family, state.locale)),
        ];
        final tile = ActionRow(
          title: codeFirst && entry.code.isNotEmpty
              ? entry.code
              : entry.readingTitle,
          detail: codeFirst && entry.code.isNotEmpty
              ? [
                  entry.readingTitle,
                  if (entry.isBookTopic)
                    entry.illustratedBook!.title(state.locale),
                ].join(' · ')
              : details.isEmpty
              ? null
              : details.join(' · '),
          accent: highlightFirst && index == 0,
          leading: IconBlock(
            codeFirst
                ? Icons.tag_rounded
                : entry.quiz != null
                ? Icons.quiz_outlined
                : entry.illustratedBook != null
                ? Icons.auto_stories_outlined
                : _sectionIcon(entry.section),
            tone: codeFirst
                ? coral
                : entry.illustratedBook != null
                ? violet
                : linkInk,
            size: 36,
          ),
          onTap: () => _openArticle(context, state, entry, query: query),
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
    this.focus,
  });
  final AppState state;
  final TsdSearchScope scope;
  final FocusNode? focus;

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
          title: Padding(
            padding: EdgeInsets.only(
              left: widget.scope == TsdSearchScope.library ? 14 : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                if (widget.scope != TsdSearchScope.library &&
                    MediaQuery.textScalerOf(context).scale(16) < 22)
                  Text(
                    familyName('three-phase', state.locale),
                    style: const TextStyle(
                      color: outline,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            LanguageSwitch(state: state),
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
                  autofocus: widget.focus == null,
                  focusNode: widget.focus,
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
                    query: _term,
                  ),
                )
              else if (_term.isEmpty)
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(hint, style: smallStyle),
                        const SizedBox(height: 20),
                        if (widget.scope == TsdSearchScope.library ||
                            widget.scope.byNumber) ...[
                          Text(
                            state.label('Try a search', 'खोजकर देखें'),
                            style: sectionStyle,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final term in [
                                'F0101 P1',
                                if (!widget.scope.byNumber) ...[
                                  'VCB',
                                  'ABB',
                                  'WAG5',
                                ],
                              ])
                                ActionChip(
                                  avatar: const Icon(
                                    Icons.north_west_rounded,
                                    color: linkInk,
                                    size: 16,
                                  ),
                                  label: Text(term),
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(color: hairline),
                                  onPressed: () {
                                    _query.text = term;
                                    _debounce?.cancel();
                                    FocusScope.of(context).unfocus();
                                    setState(() => _term = term);
                                  },
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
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
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: RailLoader(),
                          ),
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
                                query: _term,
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
  const ArticleScreen({
    super.key,
    required this.state,
    required this.selected,
    this.query = '',
  });
  final String query;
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
      if (entry != null &&
          (entry.illustratedBook == IllustratedBook.mcbReset ||
              entry.trafficChapter != null ||
              entry.conventionalChapter != null)) {
        return _ManualChapter(
          key: ValueKey(entry.id),
          state: state,
          parts: [entry],
          selected: entry,
          query: query,
        );
      }
      if (selected.manualChapter != null) {
        final parts = _illustratedPages(state, IllustratedBook.hindiManual)
            .where((item) => item.manualChapter == selected.manualChapter)
            .toList();
        if (parts.isNotEmpty) {
          return _ManualChapter(
            key: ValueKey((parts.first.id, parts.length)),
            state: state,
            parts: parts,
            selected: selected,
            query: query,
          );
        }
      }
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
                title: entry.readingTitle,
                contextLabel: entry.isBookTopic
                    ? entry.source
                    : familyName(entry.family, state.locale),
                badge: entry.code.isEmpty
                    ? null
                    : FaultCode(entry.code, stamp: true),
              ),
              if (!entry.isBookTopic && entry.source.trim().isNotEmpty) ...[
                const SizedBox(height: 14),
                ContentCallout(
                  icon: Icons.book_outlined,
                  label: state.label('Source', 'स्रोत'),
                  text: entry.source,
                ),
              ],
              if (entry.isBookTopic &&
                  (book == IllustratedBook.quickTips
                      ? state.locale == 'hi'
                      : state.locale == 'en'))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    state.label(
                      'Original text in Hindi',
                      'मूल पाठ अंग्रेज़ी में है',
                    ),
                    style: smallStyle,
                  ),
                ),
              const SizedBox(height: 14),
              SelectionArea(
                child: _articleBody(context, state, entry.readerHtml),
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

Widget _articleBody(BuildContext context, AppState state, String data) => Html(
  data: data,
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
      final target = state.entries.where((entry) => entry.id == id).firstOrNull;
      if (target != null) _openArticle(context, state, target);
    }
  },
);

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
        return const Center(
          child: Padding(padding: EdgeInsets.all(32), child: RailLoader()),
        );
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
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: hairline),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      image,
                      Container(
                        color: statusPaper,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.zoom_in_rounded,
                              color: linkInk,
                              size: 19,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                widget.state.label(
                                  'Zoom diagram',
                                  'चित्र बड़ा करें',
                                ),
                                style: labelStyle.copyWith(
                                  color: linkInk,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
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
    appBar: handbookAppBar(
      title: Padding(
        padding: const EdgeInsets.only(left: 14),
        child: Text(state.label('Profile', 'प्रोफ़ाइल')),
      ),
      actions: [
        LanguageSwitch(state: state),
        const SizedBox(width: 14),
      ],
    ),
    body: ReaderBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: const BoxDecoration(
              color: headerInk,
              borderRadius: radius,
            ),
            child: Row(
              children: [
                const IconBlock(
                  Icons.person_rounded,
                  tone: Colors.white,
                  size: 50,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (state.session?.account.name.isNotEmpty ?? false)
                        Text(
                          state.session!.account.name,
                          style: sectionStyle.copyWith(color: Colors.white),
                        ),
                      Text(
                        state.session?.account.email ?? '',
                        style: smallStyle.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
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
            child: _busy
                ? const RailLoader()
                : Text(state.label('Save profile', 'प्रोफ़ाइल सेव करें')),
          ),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_status!),
            ),
          const SizedBox(height: 12),
          TextButton.icon(
            icon: const Icon(Icons.logout_rounded),
            style: TextButton.styleFrom(foregroundColor: danger),
            onPressed: _busy ? null : state.logout,
            label: Text(state.label('Sign out', 'लॉग आउट करें')),
          ),
        ],
      ),
    ),
  );
}
