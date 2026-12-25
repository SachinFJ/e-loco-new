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
    'Private Traffic release includes every chapter and can open each grid offline',
    () async {
      final assets = await AssetManifest.loadFromAssetBundle(rootBundle);
      if (!assets.listAssets().contains('assets/traffic/entries.json')) return;
      final repo = TsdRepository(AppApi());
      final catalog = await repo.withBundledGuide([]);
      final rows = catalog.entries
          .where((e) => e.trafficChapter != null)
          .toList();
      expect(rows, hasLength(70));
      for (final locale in ['hi', 'en']) {
        final chapters = rows.where((e) => e.locale == locale);
        expect(
          chapters.map((e) => e.trafficChapter),
          orderedEquals(List.generate(35, (i) => i + 1)),
        );
        final search = TsdSearch(rows);
        for (final term in [
          'FOIS',
          'पृथक्करण',
          'Train parting',
          'इंजन सीटी कोड',
          'SSDAC',
        ]) {
          expect(search.find(term, locale), isNotEmpty, reason: term);
          expect(
            search.find(term, locale, scope: TsdSearchScope.directory),
            isEmpty,
          );
        }
        expect(chapters.last.html.split('<p>').length - 1, 70);
        expect(chapters.every((e) => !e.html.contains(' ।')), isTrue);
        expect(
          chapters.every((e) => !e.inDirectory && !e.html.contains('PDF ')),
          isTrue,
        );
      }
      final ids = rows.expand((e) => e.imageIds).toSet();
      expect(ids, hasLength(28));
      for (final id in ids) {
        expect((await repo.media(id))!.take(2), [255, 216]);
      }
    },
  );
  testWidgets(
    'Traffic is separate on home, searches text and navigates only between its chapters',
    (tester) async {
      final state = AppState()..locale = 'hi';
      addTearDown(state.dispose);
      state.entries = [
        for (final n in [1, 2])
          TsdEntry(
            id: 't$n',
            articleKey: 'traffic-hindi-notes-topic-0$n-001',
            locale: 'hi',
            family: 'traffic',
            section: 'reference',
            title: 'अध्याय का शीर्षक $n',
            code: '',
            html: '<h3>उपशीर्षक</h3><p>1. पाठ $n</p>',
            searchText: 'पाठ $n',
            source: 'अध्याय का शीर्षक $n',
            sourceFile: 'sample.pdf',
          ),
      ];
      await tester.binding.setSurfaceSize(const Size(340, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: tsdTheme,
          home: LibraryScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();
      final link = find.text('यातायात संदर्भ नोट्स');
      await tester.ensureVisible(link);
      await tester.pumpAndSettle();
      await tester.tap(link);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'पाठ 1');
      await tester.pumpAndSettle();
      await tester.tap(find.text('अध्याय का शीर्षक 1'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.text('अगला अध्याय'), findsOneWidget);
      await tester.tap(find.text('अगला अध्याय'));
      await tester.pumpAndSettle();
      expect(find.text('पाठ 2'), findsOneWidget);
      expect(find.text('पिछला अध्याय'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
