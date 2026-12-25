part of 'reader.dart';

List<TsdEntry> _trafficChapters(AppState state) =>
    state.entries
        .where(
          (entry) =>
              entry.trafficChapter != null && entry.locale == state.locale,
        )
        .toList()
      ..sort((a, b) => a.trafficChapter!.compareTo(b.trafficChapter!));

class _TrafficLink extends StatelessWidget {
  const _TrafficLink({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(familyName('traffic', state.locale), style: sectionStyle),
      const SizedBox(height: 10),
      ActionRow(
        leading: const _Cover(Icons.traffic_outlined, Color(0xff056d72)),
        title: state.label(
          'Traffic · Hindi Reference Notes',
          'यातायात संदर्भ नोट्स',
        ),
        detail: state.label(
          'Signals, rules and train working',
          'सिगनल, नियम और गाड़ी संचालन',
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => _TrafficBook(state: state)),
        ),
      ),
    ],
  );
}

class _TrafficBook extends StatefulWidget {
  const _TrafficBook({required this.state});
  final AppState state;
  @override
  State<_TrafficBook> createState() => _TrafficBookState();
}

class _TrafficBookState extends State<_TrafficBook> {
  final _field = TextEditingController();
  final _scroll = ScrollController();
  List<TsdEntry>? _catalog;
  String? _language;
  late List<TsdEntry> _chapters;
  late TsdSearch _search;
  String _query = '';

  @override
  void dispose() {
    _field.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filter(String value) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _query = value.trim());
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final t = state.label;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (!identical(state.entries, _catalog) || state.locale != _language) {
          _language = state.locale;
          _catalog = state.entries;
          _chapters = _trafficChapters(state);
          _search = TsdSearch(_chapters);
        }
        final results = _query.isEmpty
            ? _chapters
            : _search.find(_query, state.locale);
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: contentAppBar(
            title: familyName('traffic', state.locale),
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
                    onChanged: _filter,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search_rounded),
                      hintText: t(
                        'Search notes or rule numbers',
                        'विषय या नियम संख्या खोजें',
                      ),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: t('Clear search', 'खोज साफ़ करें'),
                              onPressed: () {
                                _field.clear();
                                _filter('');
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: state.refresh,
                    child: ListView.builder(
                      controller: _scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 30),
                      itemCount: results.length + 1,
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          if (_chapters.isEmpty) {
                            return _CacheStatus(state: state);
                          }
                          if (_query.isNotEmpty) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                results.isEmpty
                                    ? t(
                                        'No chapters found',
                                        'कोई अध्याय नहीं मिला',
                                      )
                                    : t(
                                        'Matching chapters (${results.length})',
                                        'मिलते अध्याय (${results.length})',
                                      ),
                                style: labelStyle,
                              ),
                            );
                          }
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: headerInk,
                              borderRadius: radius,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t(
                                    'ZRTI Bhusawal · 2012',
                                    'क्षेत्रीय रेल प्रशिक्षण संस्थान, भुसावल · 2012',
                                  ),
                                  style: smallStyle.copyWith(
                                    color: const Color(0xffbcd5ff),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  t(
                                    'Traffic · Hindi Reference Notes',
                                    'यातायात संदर्भ नोट्स',
                                  ),
                                  style: chapterTextStyle(21).copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    height: 1.4,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  t(
                                    '34 chapters · 70 abbreviations',
                                    '34 अध्याय · 70 संक्षिप्त शब्द',
                                  ),
                                  style: readerBodyText.copyWith(
                                    fontSize: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                        final entry = results[i - 1];
                        final n = entry.trafficChapter!;
                        return Column(
                          children: [
                            ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 3,
                              ),
                              leading: Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: statusPaper,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                alignment: Alignment.center,
                                child: n == 35
                                    ? const Icon(
                                        Icons.sort_by_alpha_rounded,
                                        color: linkInk,
                                        size: 20,
                                      )
                                    : Text(
                                        n.toString().padLeft(2, '0'),
                                        style: labelStyle.copyWith(
                                          color: linkInk,
                                        ),
                                      ),
                              ),
                              title: Text(
                                entry.title,
                                style: readerBodyText.copyWith(
                                  fontWeight: FontWeight.w600,
                                  height: 1.44,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                                color: outline,
                              ),
                              onTap: () {
                                FocusScope.of(context).unfocus();
                                _openArticle(
                                  context,
                                  state,
                                  entry,
                                  query: _query,
                                );
                              },
                            ),
                            const Divider(height: 1),
                          ],
                        );
                      },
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
