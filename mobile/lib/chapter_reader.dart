part of 'reader.dart';

/// A chapter is one scrollable document. Keep the scroll origin on the matched
/// paragraph so that jumping through a long illustrated chapter is instantaneous.
class _ManualChapter extends StatefulWidget {
  const _ManualChapter({
    super.key,
    required this.state,
    required this.parts,
    required this.selected,
    required this.query,
  });
  final AppState state;
  final List<TsdEntry> parts;
  final TsdEntry selected;
  final String query;
  @override
  State<_ManualChapter> createState() => _ManualChapterState();
}

class _ManualChapterState extends State<_ManualChapter> {
  AppState get state => widget.state;
  int get number => widget.parts.first.manualChapter!;
  final _blocks = <dom.Element>[];
  final _sections = <int>[];
  final _matches = <int>[];
  int _origin = 0;
  int _generation = 0;
  int _match = 0;
  double _size = 16.5;
  static final _point = RegExp(r'^([0-9]{1,3}[.)]|•)\s+(.+)$', dotAll: true);

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(covariant _ManualChapter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.parts.first != widget.parts.first ||
        oldWidget.query != widget.query) {
      _read();
      _generation++;
    }
  }

  void _read() {
    _origin = 0;
    _match = 0;
    _blocks.clear();
    _sections.clear();
    _matches.clear();
    final term = normalizeSearch(widget.query);
    final legacy = widget.parts.length > 1;
    for (final part in widget.parts) {
      if (legacy && widget.selected.articleKey == part.articleKey) {
        _origin = _blocks.length + 1;
      }
      final elements = parseFragment(part.readerHtml).children;
      if (legacy &&
          number > 3 &&
          part != widget.parts.first &&
          elements.firstOrNull?.localName != 'h3' &&
          !(elements.firstOrNull?.text.startsWith(part.title) ?? false)) {
        _blocks.add(dom.Element.tag('h4')..text = part.title);
      }
      for (final block in elements) {
        if (legacy &&
            block.localName == 'h3' &&
            (block.text.startsWith('अध्याय ') || block.text == part.source)) {
          continue;
        }
        _blocks.add(block);
        if (block.localName == 'h3') _sections.add(_blocks.length);
        if (term.isNotEmpty &&
            normalizeSearch(
              '${block.text} ${block.attributes['alt'] ?? ''}',
            ).contains(term)) {
          _matches.add(_blocks.length);
        }
      }
    }
    if (_matches.isNotEmpty) _origin = _matches.first;
    if (_origin > _blocks.length) _origin = 0;
  }

  void _jump(int index) {
    setState(() {
      _origin = index;
      _generation++;
    });
  }

  Future<void> _contents() async {
    final t = state.label;
    final target = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(widget.parts.first.source, style: sectionStyle),
              leading: const Icon(Icons.vertical_align_top),
              onTap: () => Navigator.pop(context, 0),
            ),
            for (final i in _sections)
              ListTile(
                title: Text(_blocks[i - 1].text, style: labelStyle),
                onTap: () => Navigator.pop(context, i),
              ),
            ListTile(
              leading: const Icon(Icons.vertical_align_bottom),
              title: Text(t('End of chapter', 'अध्याय का अंत')),
              onTap: () => Navigator.pop(context, _blocks.length),
            ),
          ],
        ),
      ),
    );
    if (mounted && target != null) _jump(target);
  }

  Widget _paragraph(dom.Element block) {
    final style = readerBodyText.copyWith(fontSize: _size, height: 1.65);
    final value = block.text.trim();
    if (block.localName == 'h3' || block.localName == 'h4') {
      final major = block.localName == 'h3';
      return Semantics(
        header: true,
        child: Padding(
          padding: EdgeInsets.only(top: major ? 12 : 5),
          child: Text(
            value,
            style: style.copyWith(
              fontWeight: FontWeight.w700,
              color: major ? linkInk : ink,
              fontSize: _size + (major ? 2 : 0.5),
              height: 1.45,
            ),
          ),
        ),
      );
    }
    if (block.localName == 'p' && block.children.isEmpty) {
      final point = _point.firstMatch(value);
      if (point == null) return Text(value, style: style);
      final body = point[2]!;
      final split = number == 2 ? body.indexOf(' - ') : -1;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 28),
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                point[1]!,
                style: style.copyWith(
                  color: linkInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: style,
                children: [
                  if (split > 0)
                    TextSpan(
                      text: body.substring(0, split),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  TextSpan(text: split > 0 ? body.substring(split) : body),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return _articleBody(context, state, block.outerHtml);
  }

  Widget _navigation() {
    final t = state.label;
    final entries = _illustratedPages(state, IllustratedBook.hindiManual);
    Widget? button(int delta) {
      final next = entries
          .where((e) => e.manualChapter == number + delta)
          .firstOrNull;
      if (next == null) return null;
      return TextButton.icon(
        onPressed: () => Navigator.pushReplacement(
          context,
          MaterialPageRoute<void>(
            builder: (_) => ArticleScreen(state: state, selected: next),
          ),
        ),
        icon: Icon(
          delta < 0 ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
          size: 19,
        ),
        iconAlignment: delta < 0 ? IconAlignment.start : IconAlignment.end,
        label: Text(
          delta < 0
              ? t('Previous chapter', 'पिछला अध्याय')
              : t('Next chapter', 'अगला अध्याय'),
        ),
      );
    }

    return Column(
      children: [
        const Divider(),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [?button(-1), ?button(1)],
        ),
        TextButton.icon(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.close_rounded),
          label: Text(t('Close chapter', 'अध्याय बंद करें')),
        ),
      ],
    );
  }

  Widget _item(int index) {
    final t = state.label;
    if (index == 0) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 10),
        child: ContentHeading(
          title: widget.parts.first.source,
          contextLabel: t('Chapter $number', 'अध्याय $number'),
        ),
      );
    }
    if (index > _blocks.length) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 28),
        child: _navigation(),
      );
    }
    final highlight = _matches.isNotEmpty && _matches[_match] == index;
    return ColoredBox(
      color: highlight ? const Color(0xfffff4cf) : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
        child: _paragraph(_blocks[index - 1]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = state.label;
    const center = ValueKey('chapter-start');
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: contentAppBar(
        title: IllustratedBook.hindiManual.title(state.locale),
        actions: [
          if (_sections.isNotEmpty)
            IconButton(
              onPressed: _contents,
              tooltip: t('Jump to heading', 'शीर्षक पर जाएँ'),
              icon: const Icon(Icons.toc_rounded),
            ),
          PopupMenuButton<double>(
            tooltip: t('Text size', 'अक्षर का आकार'),
            icon: const Icon(Icons.text_fields_rounded),
            initialValue: _size,
            onSelected: (v) => setState(() => _size = v),
            itemBuilder: (_) => [
              for (final (v, name) in [
                (15.0, t('Small', 'छोटा')),
                (16.5, t('Standard', 'सामान्य')),
                (19.0, t('Large', 'बड़ा')),
                (22.0, t('Extra large', 'बहुत बड़ा')),
              ])
                PopupMenuItem(
                  value: v,
                  child: Text(name, style: TextStyle(fontSize: v)),
                ),
            ],
          ),
        ],
      ),
      body: ReaderBody(
        child: Column(
          children: [
            if (_matches.isNotEmpty)
              ColoredBox(
                color: statusPaper,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        widget.query,
                        style: labelStyle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text('${_match + 1} / ${_matches.length}'),
                    for (final step in [-1, 1])
                      IconButton(
                        tooltip: step < 0
                            ? t('Previous match', 'पिछला परिणाम')
                            : t('Next match', 'अगला परिणाम'),
                        icon: Icon(
                          step < 0
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                        ),
                        onPressed: _matches.length < 2
                            ? null
                            : () {
                                _match = (_match + step) % _matches.length;
                                _jump(_matches[_match]);
                              },
                      ),
                    IconButton(
                      tooltip: t('Close search', 'खोज बंद करें'),
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _matches.clear()),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: SelectionArea(
                child: CustomScrollView(
                  key: ValueKey(_generation),
                  center: center,
                  slivers: [
                    if (_origin > 0)
                      SliverList.builder(
                        itemCount: _origin,
                        itemBuilder: (_, i) => _item(_origin - 1 - i),
                      ),
                    SliverList.builder(
                      key: center,
                      itemCount: _blocks.length + 2 - _origin,
                      itemBuilder: (_, i) => _item(_origin + i),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
