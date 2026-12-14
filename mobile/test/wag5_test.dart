import 'package:blank_app_name/content_reader.dart';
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
            {
              'type': 'text',
              'page': 1,
              'text': 'स्विच की\nपोजीशन\n1. पहला बिंदु\nनोट :- संदर्भ देखें।',
            },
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
  test('Book text reflows PDF lines and keeps notes and numbered steps', () {
    const source =
        'करंट में अंतर होने से व्हील\r\n'
        'स्लिप आता है। वोल्टेज\r\n'
        '1.5 kV दर्ज है।\r\n'
        'नोट :- रिकॉर्ड की\r\n'
        'जाँच करें।\r\n'
        '1. पहला बिंदु\r\n'
        '   जारी है।\r\n'
        '2) दूसरा बिंदु\r\n\r\n'
        'अलग अनुच्छेद।';

    expect(bookParagraphs(source), [
      'करंट में अंतर होने से व्हील स्लिप आता है। वोल्टेज 1.5 kV दर्ज है।',
      'नोट :- रिकॉर्ड की जाँच करें।',
      '1. पहला बिंदु जारी है।',
      '2) दूसरा बिंदु',
      'अलग अनुच्छेद।',
    ]);
    expect(bookParagraphs('पद\tनाम\n1\tअनिल'), ['पद  नाम', '1  अनिल']);
    expect(bookParagraphs('कट इन 4.0\nकट आउट 3.5', tableCell: true), [
      'कट इन 4.0',
      'कट आउट 3.5',
    ]);
  });

  test('WAG5 indexes the Hindi headings and equipment in source tables', () {
    final book = sampleBook();
    expect(book.find('rotary switch').single.title, 'रोटरी स्विच');
    expect(book.find('रोटरी स्वीच').single.title, 'रोटरी स्विच');
    expect(book.find('HMCS2').single.blocks.last.rows!.last.last, 'TM 4,5,6');
    expect(book.pages.last.printed, 40);
  });

  testWidgets(
    'WAG5 uses the chapter layout across page breaks and scales text',
    (tester) async {
      final state = AppState()..wag5 = sampleBook();
      addTearDown(state.dispose);
      await tester.binding.setSurfaceSize(const Size(340, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: tsdTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.35)),
            child: child!,
          ),
          home: LibraryScreen(state: state),
        ),
      );

      await tester.ensureVisible(find.text('Conventional'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conventional'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('WAG5 Book'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('3. विद्युत उपकरण'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('रोटरी स्विच'));
      await tester.pumpAndSettle();

      expect(find.text('स्विच की पोजीशन'), findsOneWidget);
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('पहला बिंदु'), findsOneWidget);
      expect(find.text('नोट :-'), findsOneWidget);
      expect(find.text('संदर्भ देखें।'), findsOneWidget);
      expect(find.textContaining('PDF page'), findsNothing);
      expect(find.text('Hindi source'), findsNothing);
      TextStyle styleOf(String text) =>
          tester.widget<Text>(find.text(text)).style!;
      expect(styleOf('स्विच की पोजीशन'), chapterTextStyle(16.5));
      expect(styleOf('पहला बिंदु'), chapterTextStyle(16.5));
      expect(styleOf('1.').color, linkInk);
      expect(tester.getTopLeft(find.text('1.')).dx, 18);
      expect(
        tester.getTopLeft(find.text('पहला बिंदु')).dx,
        greaterThanOrEqualTo(46),
      );
      expect(find.text('HMCS2'), findsOneWidget);
      expect(find.text('TM 4,5,6'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Text size'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Extra large'));
      await tester.pumpAndSettle();
      expect(styleOf('पहला बिंदु'), chapterTextStyle(22));
      expect(styleOf('संदर्भ देखें।'), chapterTextStyle(22));
      expect(styleOf('HMCS2').fontSize, closeTo(17.6, 0.01));
      expect(find.byType(SingleChildScrollView), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
