import 'package:blank_app_name/design.dart';
import 'package:blank_app_name/reader.dart';
import 'package:blank_app_name/state.dart';
import 'package:blank_app_name/wag5.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Wag5Book sampleBook() => Wag5Book.fromJson({
  'title': 'WAG5 Book',
  'pages': [
    {'number': 1, 'printed': 39, 'figureOnly': false},
    {'number': 2, 'printed': 40, 'figureOnly': false},
  ],
  'chapters': [
    {
      'number': 3,
      'title': 'विद्युत उपकरण',
      'from': 1,
      'to': 2,
      'slices': [
        {
          'title': 'रोटरी स्विच',
          'depth': 1,
          'page': 1,
          'blocks': [
            {'type': 'text', 'page': 1, 'text': 'स्विच की पोजीशन'},
            {
              'type': 'table',
              'page': 2,
              'rows': [
                ['पोजीशन', 'HMCS1', 'HMCS2'],
                ['1', 'TM 1,2,3', 'TM 4,5,6'],
              ],
            },
          ],
        },
      ],
    },
  ],
});

void main() {
  test('WAG5 indexes the Hindi headings and equipment in source tables', () {
    final book = sampleBook();
    expect(book.find('rotary switch').single.title, 'रोटरी स्विच');
    expect(book.find('रोटरी स्वीच').single.title, 'रोटरी स्विच');
    expect(book.find('HMCS2').single.blocks.last.rows!.last.last, 'TM 4,5,6');
    expect(book.pages.last.printed, 40);
  });

  testWidgets('Conventional opens WAG5 chapters, tables and original pages', (
    tester,
  ) async {
    final state = AppState()..wag5 = sampleBook();
    addTearDown(state.dispose);
    await tester.binding.setSurfaceSize(const Size(410, 930));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: tsdTheme,
        home: LibraryScreen(state: state),
      ),
    );

    await tester.ensureVisible(find.text('Conventional'));
    await tester.tap(find.text('Conventional'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WAG5 Book'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3. विद्युत उपकरण'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('रोटरी स्विच'));
    await tester.pumpAndSettle();

    expect(find.text('PDF page 2 · Book page 40'), findsOneWidget);
    expect(find.text('HMCS2'), findsOneWidget);
    expect(find.text('TM 4,5,6'), findsOneWidget);
  });
}
