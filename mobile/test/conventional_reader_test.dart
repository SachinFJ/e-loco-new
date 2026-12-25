import 'package:blank_app_name/data.dart';
import 'package:blank_app_name/design.dart';
import 'package:blank_app_name/reader.dart';
import 'package:blank_app_name/state.dart';
import 'package:blank_app_name/tsd.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Private conventional edition includes 54 searchable topics and offline drawings',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      if (!manifest.listAssets().contains('assets/conventional/entries.json')) {
        return;
      }
      final repo = TsdRepository(AppApi());
      final catalog = await repo.withBundledGuide([]);
      final entries = catalog.entries
          .where((e) => e.conventionalChapter != null)
          .toList();
      expect(entries.length, 108);
      final ids = entries.expand((e) => e.imageIds).toSet();
      expect(ids.length, 46);
      for (final id in ids) {
        expect((await repo.media(id))!.take(2), [255, 216]);
      }
      for (final locale in ['hi', 'en']) {
        final topics = entries.where((e) => e.locale == locale).toList();
        expect(topics.map((e) => e.conventionalChapter).toSet().length, 9);
        expect(
          topics.every(
            (e) =>
                e.readerHtml.isNotEmpty &&
                !e.inDirectory &&
                !e.html.contains('View original'),
          ),
          isTrue,
        );
        final index = TsdSearch(topics);
        for (final term in [
          'FDCS-9648',
          'Q118',
          'QVSL',
          'KIT2/3',
          'ICDJ',
          'मेधा',
          'रिले',
        ]) {
          expect(index.find(term, locale), isNotEmpty, reason: term);
          expect(
            index.find(term, locale, scope: TsdSearchScope.directory),
            isEmpty,
          );
        }
        expect(
          topics.firstWhere((e) => e.articleKey.endsWith('08-001')).html,
          contains('Display messages 11–18'),
        );
      }
    },
  );
  testWidgets(
    'Conventional links from WAG5 shelf to searchable topics and adjacent topic',
    (tester) async {
      final state = AppState()..locale = 'en';
      addTearDown(state.dispose);
      state.entries = [
        for (final i in [1, 2])
          TsdEntry(
            id: 'ac$i',
            articleKey: 'conventional-ac-tsd-topic-01-00$i',
            locale: 'en',
            family: 'conventional',
            section: 'reference',
            title: 'Topic $i',
            code: '',
            html: '<h3>Heading</h3><p>Indication $i</p>',
            searchText: 'Indication $i',
            source: 'Relays',
            sourceFile: 'sample.pdf',
          ),
      ];
      await tester.binding.setSurfaceSize(const Size(340, 790));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: tsdTheme,
          home: LibraryScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Conventional'));
      await tester.pumpAndSettle();
      expect(find.text('WAG5 Book'), findsOneWidget);
      await tester.tap(find.text('WAG-5 / WAP-4 TSD'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Relays'));
      await tester.pumpAndSettle();
      expect(find.text('Topic 2'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Indication 1');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Topic 1'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1'), findsOneWidget);
      await tester.tap(find.text('Next topic'));
      await tester.pumpAndSettle();
      expect(find.text('Indication 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
