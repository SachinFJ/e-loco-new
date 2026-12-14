import 'package:blank_app_name/design.dart';
import 'package:blank_app_name/reader.dart';
import 'package:blank_app_name/state.dart';
import 'package:blank_app_name/tsd.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TsdEntry topic(String id, String code, String title) => TsdEntry(
  id: id,
  articleKey: 'three-phase-hindi-manual-topic-17-$id',
  locale: 'en',
  family: 'three-phase',
  section: 'instructions',
  title: '$code · $title',
  code: code,
  html:
      '<h3>Fault message</h3><p>Example</p><hr><h4>View original</h4><p><a href="media/${'a' * 64}">PDF 1</a></p>',
  searchText: title,
  source: 'Troubleshooting by fault message',
  sourceFile: 'test.pdf',
  directoryGroup: 'instructions',
  directoryOrder: 1,
);

void main() {
  testWidgets(
    'A chapter opens directly, with numbered paragraphs and inline subheadings',
    (tester) async {
      const entry = TsdEntry(
        id: 'manual',
        articleKey: 'three-phase-hindi-manual-topic-03-001',
        locale: 'en',
        family: 'three-phase',
        section: 'instructions',
        title: 'Advantages',
        code: '',
        source: 'Advantages',
        sourceFile: 'manual.pdf',
        directoryGroup: 'instructions',
        searchText: 'Advantages Point',
        html:
            '<p>Introduction</p><h3>Motors</h3><p>1. Point one</p><p>2. Point two</p><h4>Detail</h4><p>Third paragraph</p><hr /><h4>View original</h4><p>PDF 14</p>',
      );
      final state = AppState()..entries = [entry];
      addTearDown(state.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: tsdTheme,
          home: LibraryScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();
      for (final title in [
        'All books',
        'Three Phase Hindi Manual',
        'Advantages',
      ]) {
        final tile = find.text(title).first;
        await Scrollable.ensureVisible(tester.element(tile));
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      expect(find.text('Chapter 3'), findsOneWidget);
      expect(find.text('Introduction'), findsOneWidget);
      expect(find.text('Point one', findRichText: true), findsOneWidget);
      expect(find.text('Point two', findRichText: true), findsOneWidget);
      expect(find.text('Detail'), findsOneWidget);
      expect(find.text('View original'), findsNothing);
      expect(find.text('PDF 14'), findsNothing);
      await tester.tap(find.byTooltip('Jump to heading'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Motors').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Point');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Advantages').first);
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Next match'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'On small screens open chapters, filter subsystems, read and return to search',
    (tester) async {
      final a = topic('001', 'F0101P1', 'Message one');
      final b = topic('002', 'F0202P1', 'Message two');
      final state = AppState()..entries = [b, a];
      addTearDown(state.dispose);
      expect(a.imageIds, isEmpty);
      expect(a.readerHtml, isNot(contains('View original')));
      await tester.binding.setSurfaceSize(const Size(320, 670));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: tsdTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.45)),
            child: child!,
          ),
          home: LibraryScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String name) async {
        final f = find.text(name).first;
        await Scrollable.ensureVisible(tester.element(f), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tap('All books');
      await tap('Three Phase Hindi Manual');
      await tap(a.source);
      await tap('SS 02');
      expect(find.text('Message one'), findsNothing);
      await tap('Message two');
      expect(find.text('Original text in Hindi'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Contents'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'F0101P1');
      await tester.pumpAndSettle();
      expect(find.text('Message one'), findsOneWidget);
      expect(find.text('Message two'), findsNothing);
    },
  );
}
