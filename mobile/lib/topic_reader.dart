part of 'reader.dart';

class _TopicLibrary extends StatefulWidget {
  const _TopicLibrary({
    required this.state,
    required this.book,
    required this.pages,
    required this.search,
    required this.download,
    this.progress,
    required this.total,
    this.status,
  });
  final AppState state;
  final IllustratedBook book;
  final List<TsdEntry> pages;
  final TsdSearch search;
  final VoidCallback download;
  final int? progress;
  final int total;
  final String? status;
  @override
  State<_TopicLibrary> createState() => _TopicLibraryState();
}

class _TopicLibraryState extends State<_TopicLibrary> {
  final input = TextEditingController();
  String query = '';
  String? chapter;
  String? subsystem;
  AppState get state => widget.state;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void select(String? value) {
    FocusScope.of(context).unfocus();
    input.clear();
    setState(() {
      query = '';
      chapter = value;
      subsystem = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final groups = <String, List<TsdEntry>>{};
    for (final entry in widget.pages) {
      groups.putIfAbsent(entry.topicChapter!, () => []).add(entry);
    }
    final group = groups[chapter];
    final searching = query.isNotEmpty;
    final hits = searching
        ? widget.search
              .find(query, state.locale)
              .where(
                (e) =>
                    e.isBookTopic &&
                    (chapter == null || chapter == e.topicChapter),
              )
        : group;
    final systems = {
      for (final e in group ?? <TsdEntry>[])
        if (e.code.length >= 3) e.code.substring(1, 3),
    };
    final selected = searching ? null : subsystem;
    final items = hits
        ?.where((e) => selected == null || e.code.startsWith('F$selected'))
        .toList();
    final t = state.label;
    final count = items?.length ?? widget.pages.length;
    final manual = widget.book == IllustratedBook.hindiManual;
    final chapters = groups.values
        .where((g) => g.first.manualChapter != null)
        .length;
    final caption = group == null
        ? t('Contents', 'विषय सूची')
        : group.first.source;
    return PopScope(
      canPop: chapter == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && chapter != null) select(null);
      },
      child: Scaffold(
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
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: input,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: group != null
                        ? t('Search this chapter', 'अध्याय में खोजें')
                        : manual
                        ? t('Topic or fault number', 'विषय या फ़ॉल्ट नंबर')
                        : t('Search tips', 'टिप्स में खोजें'),
                    suffixIcon: input.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: t('Clear', 'साफ़ करें'),
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              input.clear();
                              setState(() => query = '');
                            },
                          ),
                  ),
                  onChanged: (value) => setState(() => query = value.trim()),
                ),
              ),
              if (systems.length > 1 && !searching)
                SizedBox(
                  height: 52,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final id in <String?>[null, ...systems])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            showCheckmark: false,
                            label: Text(
                              id == null ? t('All', 'सभी') : 'SS $id',
                            ),
                            selected: id == selected,
                            onSelected: (_) => setState(() => subsystem = id),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: state.refresh,
                  child: ListView.builder(
                    key: PageStorageKey(
                      (chapter ?? 'index') +
                          (selected ?? '') +
                          (searching ? 'search' : ''),
                    ),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: 1 + (items?.length ?? groups.length),
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (items == null) ...[
                              DecoratedBox(
                                decoration: panel,
                                child: Column(
                                  children: [
                                    ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(16),
                                      ),
                                      child: AspectRatio(
                                        aspectRatio:
                                            MediaQuery.textScalerOf(
                                                  context,
                                                ).scale(22) >
                                                30
                                            ? 2.25
                                            : 3.15,
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            Image.asset(
                                              'assets/sunrise.png',
                                              fit: BoxFit.cover,
                                              excludeFromSemantics: true,
                                            ),
                                            const DecoratedBox(
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    Color(0xeb091e42),
                                                    Color(0x00091e42),
                                                  ],
                                                  stops: [0, 0.72],
                                                ),
                                              ),
                                            ),
                                            Align(
                                              alignment: Alignment.centerLeft,
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 18,
                                                ),
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Icon(
                                                      manual
                                                          ? Icons
                                                                .auto_stories_rounded
                                                          : Icons.bolt_rounded,
                                                      color: const Color(
                                                        0xffffce7b,
                                                      ),
                                                      size: 25,
                                                    ),
                                                    Text(
                                                      manual
                                                          ? t(
                                                              '$chapters chapters',
                                                              '$chapters अध्याय',
                                                            )
                                                          : t(
                                                              '$count tips',
                                                              '$count टिप्स',
                                                            ),
                                                      style: sectionStyle
                                                          .copyWith(
                                                            color: Colors.white,
                                                            fontSize: 22,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 15,
                                          ),
                                      leading: const Icon(
                                        Icons.download_for_offline_outlined,
                                        color: mint,
                                      ),
                                      title: Text(
                                        t(
                                          'Download for offline reading',
                                          'ऑफ़लाइन पढ़ने के लिए डाउनलोड करें',
                                        ),
                                        style: labelStyle,
                                      ),
                                      subtitle: widget.progress != null
                                          ? Text(
                                              '${widget.progress} / ${widget.total}',
                                            )
                                          : widget.status == null
                                          ? null
                                          : Text(widget.status!),
                                      onTap: widget.progress == null
                                          ? widget.download
                                          : null,
                                    ),
                                    if (widget.progress != null &&
                                        widget.total > 0)
                                      LinearProgressIndicator(
                                        value: widget.progress! / widget.total,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                            ],
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: 12,
                                left: 2,
                              ),
                              child: Text(
                                searching
                                    ? t('Results ($count)', 'परिणाम ($count)')
                                    : caption,
                                style: sectionStyle,
                              ),
                            ),
                            if (items?.isEmpty == true)
                              Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  t('No matching topics', 'कोई विषय नहीं मिला'),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                          ],
                        );
                      }
                      final n = i - 1;
                      if (items == null) {
                        final id = groups.keys.elementAt(n);
                        final entries = groups[id]!;
                        final length = entries.length;
                        final directory = manual && (id == '17' || id == '18');
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: ActionRow(
                            title: entries.first.source,
                            detail: entries.first.manualChapter != null
                                ? null
                                : t(
                                    '$length ${length == 1 ? 'topic' : 'topics'}',
                                    '$length विषय',
                                  ),
                            leading: Container(
                              width: 42,
                              height: 46,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: directory ? successBg : statusPaper,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: id == '00'
                                  ? const Icon(Icons.subject, color: linkInk)
                                  : Text(
                                      id,
                                      style: sectionStyle.copyWith(
                                        color: directory ? mint : linkInk,
                                      ),
                                    ),
                            ),
                            onTap: () => entries.first.manualChapter != null
                                ? _openArticle(context, state, entries.first)
                                : select(id),
                          ),
                        );
                      }
                      final entry = items[n];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: Colors.white,
                          borderRadius: radius,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _openArticle(
                              context,
                              state,
                              entry,
                              query: query,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                14,
                                10,
                                14,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (entry.code.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 6,
                                            ),
                                            child: FaultCode(
                                              entry.code,
                                              stamp: true,
                                            ),
                                          ),
                                        Text(
                                          entry.readingTitle,
                                          style: labelStyle.copyWith(
                                            color: ink,
                                          ),
                                        ),
                                        if (searching &&
                                            entry.source != entry.title)
                                          Text(entry.source, style: smallStyle),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: outline,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
