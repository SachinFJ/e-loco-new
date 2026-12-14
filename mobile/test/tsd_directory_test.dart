import 'package:blank_app_name/design.dart';
import 'package:blank_app_name/reader.dart';
import 'package:blank_app_name/state.dart';
import 'package:blank_app_name/tsd.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TsdEntry sample(
  String id,
  String title, {
  String group = '',
  String code = '',
}) => TsdEntry(
  id: id,
  articleKey: id,
  locale: 'en',
  family: 'three-phase',
  section: 'faults',
  title: title,
  code: code,
  html: '',
  searchText: title,
  source: '',
  sourceFile: '',
  directoryGroup: group,
);

void main() {
  test('Manual topics can be found by number from both fault searches', () {
    final topic = sample(
      'three-phase-hindi-manual-topic-17-002',
      'F0102P1 · Example',
      code: 'F0102P1',
      group: 'instructions',
    );
    expect(topic.topicChapter, '17');
    expect(topic.readingTitle, 'Example');
    for (final scope in [
      TsdSearchScope.directoryFaultNumber,
      TsdSearchScope.threePhaseFaultNumber,
    ]) {
      expect(
        TsdSearch([topic]).find('F0102 P1', 'en', scope: scope).single,
        topic,
      );
    }
  });

  final search = TsdSearch([
    sample('legacy-fault', 'VCB stuck', code: 'F0101 P1'),
    sample('directory-fault', 'VCB stuck', code: 'F0101 P1', group: 'faults'),
    sample('circuit', 'Cab activation circuit', group: 'circuits'),
    sample('test', 'CP efficiency test', group: 'tests'),
    sample(
      'quiz',
      'Which component supplies the traction motors?',
      group: 'quiz',
    ),
  ]);

  test('directory fault-number and legacy scopes stay separate', () {
    expect(
      search
          .find('F0101P1', 'en', scope: TsdSearchScope.directoryFaultNumber)
          .single
          .id,
      'directory-fault',
    );
    expect(
      search
          .find('F0101P1', 'en', scope: TsdSearchScope.threePhaseFaultNumber)
          .single
          .id,
      'legacy-fault',
    );
    expect(
      search.find('F0101P1', 'en').map((entry) => entry.id),
      containsAll(['legacy-fault', 'directory-fault']),
    );
  });

  test('an exact fault code in a book heading beats similar codes', () {
    final bookSearch = TsdSearch([
      sample('incorrect', 'Fault F0103P1'),
      sample('correct', 'Fault F0101P1, F0102P1'),
    ]);

    expect(bookSearch.find('F0101P1', 'en').first.id, 'correct');
    expect(bookSearch.find('f 0102 p1', 'en').first.id, 'correct');
  });

  test(
    'directory topics, diagrams and quiz questions can be searched offline',
    () {
      expect(
        search
            .find('cab activation', 'en', scope: TsdSearchScope.directoryImages)
            .single
            .id,
        'circuit',
      );
      expect(
        search
            .find('CP efficiency', 'en', scope: TsdSearchScope.directoryTopics)
            .single
            .id,
        'test',
      );
      expect(
        search
            .find('traction motors', 'hi', scope: TsdSearchScope.directory)
            .single
            .id,
        'quiz',
      );
      expect(search.find('traction motors', 'hi'), isEmpty);
    },
  );

  testWidgets('Article shows its source and scrolls wide HTML tables', (
    tester,
  ) async {
    final state = AppState();
    addTearDown(state.dispose);
    await tester.binding.setSurfaceSize(const Size(340, 770));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const entry = TsdEntry(
      id: 'reference',
      articleKey: 'reference',
      locale: 'en',
      family: 'three-phase',
      section: 'reference',
      title: 'Switch reference',
      code: '',
      html:
          '<h2>Positions</h2><ol start="2"><li>Second entry</li></ol>'
          '<table><tr><th colspan="4">Switch groups</th></tr>'
          '<tr><td>A</td><td>B</td><td>C</td><td>D</td></tr></table>',
      source: 'Test reference',
      sourceFile: '',
      searchText: '',
    );
    state.entries = [entry];
    await tester.pumpWidget(
      MaterialApp(
        theme: tsdTheme,
        home: ArticleScreen(state: state, selected: entry),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test reference'), findsOneWidget);
    expect(find.text('Switch groups', findRichText: true), findsOneWidget);
    final table = find.byWidgetPredicate(
      (widget) =>
          widget is SingleChildScrollView &&
          widget.scrollDirection == Axis.horizontal,
    );
    expect(table, findsOneWidget);
    await tester.drag(table, const Offset(-120, 0));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(
      find.descendant(of: table, matching: find.byType(Scrollable)).first,
    );
    expect(scroll.position.pixels, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
