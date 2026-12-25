part of 'reader.dart';

const _acTitle = 'WAG-5 / WAP-4 TSD';

Widget _conventionalBooks(BuildContext context, AppState state) => Column(
  children: [
    _wag5Link(context, state),
    const SizedBox(height: 10),
    ActionRow(
      leading: const _Cover(
        Icons.electrical_services_rounded,
        Color(0xff155e65),
      ),
      title: _acTitle,
      detail: state.label(
        'Faults, circuits and displays · ELTC',
        'दोष, सर्किट और डिस्प्ले · ELTC',
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => _AcDirectory(state: state)),
      ),
    ),
  ],
);

List<TsdEntry> _acTopics(AppState state) =>
    state.entries
        .where((e) => e.conventionalChapter != null && e.locale == state.locale)
        .toList()
      ..sort((a, b) => a.articleKey.compareTo(b.articleKey));

class _AcDirectory extends StatefulWidget {
  const _AcDirectory({required this.state});
  final AppState state;
  @override
  State<_AcDirectory> createState() => _AcDirectoryState();
}

class _AcDirectoryState extends State<_AcDirectory> {
  final _field = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';
  String? _locale;
  List<TsdEntry>? _catalog;
  late TsdSearch _index;
  late List<List<TsdEntry>> _groups;

  @override
  void dispose() {
    _field.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filter(String text) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _query = text.trim());
  }

  Widget _topic(TsdEntry entry, {bool showGroup = false}) => ListTile(
    contentPadding: EdgeInsets.only(left: showGroup ? 4 : 16, right: 6),
    title: Text(
      entry.title,
      style: readerBodyText.copyWith(height: 1.45, fontWeight: FontWeight.w600),
    ),
    subtitle: showGroup ? Text(entry.source, style: smallStyle) : null,
    trailing: const Icon(Icons.chevron_right_rounded, color: outline),
    onTap: () {
      FocusScope.of(context).unfocus();
      _openArticle(context, widget.state, entry, query: _query);
    },
  );

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final t = state.label;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (!identical(_catalog, state.entries) || _locale != state.locale) {
          _catalog = state.entries;
          _locale = state.locale;
          final entries = _acTopics(state);
          _index = TsdSearch(entries);
          final chapters = <int, List<TsdEntry>>{};
          for (final entry in entries) {
            (chapters[entry.conventionalChapter!] ??= []).add(entry);
          }
          _groups = chapters.values.toList();
        }
        final results = _query.isEmpty
            ? null
            : _index.find(_query, state.locale);
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: contentAppBar(
            title: _acTitle,
            actions: [
              LanguageSwitch(state: state),
              const SizedBox(width: 12),
            ],
          ),
          body: ReaderBody(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: TextField(
                    controller: _field,
                    textInputAction: TextInputAction.search,
                    onChanged: _filter,
                    decoration: InputDecoration(
                      hintText: t(
                        'Fault, relay or indication',
                        'दोष, रिले या संकेत खोजें',
                      ),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: t('Clear search', 'खोज साफ़ करें'),
                              onPressed: () {
                                _field.clear();
                                _filter('');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: state.refresh,
                    child: ListView(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                      children: [
                        if (_groups.isEmpty)
                          _CacheStatus(state: state)
                        else if (results != null) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Text(
                              results.isEmpty
                                  ? t('No topics found', 'कोई विषय नहीं मिला')
                                  : t(
                                      'Matching topics (${results.length})',
                                      'मिलते विषय (${results.length})',
                                    ),
                              style: labelStyle,
                            ),
                          ),
                          for (final e in results) ...[
                            _topic(e, showGroup: true),
                            const Divider(height: 1),
                          ],
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(18),
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: headerInk,
                              borderRadius: radius,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t('ELTC · Uslapur', 'ELTC · उसलापुर'),
                                  style: smallStyle.copyWith(
                                    color: const Color(0xffbcd5ff),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  t(
                                    'AC troubleshooting directory',
                                    'एसी लोको दोष निवारण',
                                  ),
                                  style: sectionStyle.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'WAG-5, WAP-4, WAG-7, WAM-4 (6P), WAP-1',
                                  style: smallStyle.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  t(
                                    'Original text in English',
                                    'मूल पाठ अंग्रेज़ी में है',
                                  ),
                                  style: smallStyle.copyWith(
                                    color: const Color(0xffbcd5ff),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final group in _groups) ...[
                            ExpansionTile(
                              key: PageStorageKey(
                                group.first.conventionalChapter,
                              ),
                              tilePadding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 4,
                              ),
                              shape: const Border(),
                              leading: Container(
                                width: 38,
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: statusPaper,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Text(
                                  group.first.conventionalChapter
                                      .toString()
                                      .padLeft(2, '0'),
                                  style: labelStyle.copyWith(color: linkInk),
                                ),
                              ),
                              title: Text(
                                group.first.source,
                                style: readerBodyText.copyWith(
                                  fontWeight: FontWeight.w600,
                                  height: 1.4,
                                ),
                              ),
                              children: [for (final e in group) _topic(e)],
                            ),
                            const Divider(height: 1),
                          ],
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
}
