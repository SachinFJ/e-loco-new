import 'dart:convert';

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
    'Release bundle works offline and synced rows take precedence',
    () async {
      final repo = TsdRepository(AppApi());
      final assets = await AssetManifest.loadFromAssetBundle(rootBundle);
      final hasGuide = assets.listAssets().contains('assets/mcb/entries.json');
      final all = await repo.withBundledGuide([]);
      final guide = all.entries
          .where((e) => e.illustratedBook == IllustratedBook.mcbReset)
          .toList();
      final local = (entries: guide, search: TsdSearch(guide));
      if (!hasGuide) {
        expect(local.entries, isEmpty);
        return;
      }
      expect(local.entries, hasLength(2));
      for (final language in ['en', 'hi']) {
        for (final term in [
          'MCB reset',
          'Merlin Gerin',
          'GZ1E08',
          'बैटरी',
          'प्लंजर',
          'सर्किट ब्रेकर',
        ]) {
          expect(local.search.find(term, language).single.locale, language);
        }
      }
      final images = local.entries.first.imageIds.toList();
      expect(images.toSet(), hasLength(11));
      expect(local.entries.last.imageIds, orderedEquals(images));
      for (final id in images) {
        final image = await repo.media(id);
        expect(image!.take(2), [0xff, 0xd8]);
      }
      final raw =
          jsonDecode(await rootBundle.loadString('assets/mcb/entries.json'))
              as List;
      raw.first['title'] = 'Synced guide';
      final merged = await repo.withBundledGuide([
        {'id': raw.first['id'], 'value': jsonEncode(raw.first)},
      ]);
      expect(
        merged.entries.where(
          (e) => e.illustratedBook == IllustratedBook.mcbReset,
        ),
        hasLength(2),
      );
      expect(merged.entries.first.title, 'Synced guide');
    },
  );

  testWidgets(
    'MCB opens directly as one chapter with heading jumps on a narrow screen',
    (tester) async {
      const entry = TsdEntry(
        id: 'mcb-en',
        articleKey: 'three-phase-mcb-reset-topic-01-001',
        locale: 'en',
        family: 'three-phase',
        section: 'instructions',
        code: '',
        title: 'Circuit breakers',
        source: 'Circuit breakers',
        sourceFile: 'sample.pdf',
        directoryGroup: 'instructions',
        searchText: 'MCB Reset ABB',
        html: '<h3>ABB</h3><p>1. Example</p><h3>Schneider</h3><p>2. Detail</p>',
      );
      final state = AppState()..entries = [entry];
      addTearDown(state.dispose);
      await tester.binding.setSurfaceSize(const Size(340, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: tsdTheme,
          home: LibraryScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();
      for (final title in ['All books', 'MCB Reset']) {
        final tile = find.text(title).first;
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      expect(find.text('Circuit breakers'), findsOneWidget);
      expect(find.text('Example'), findsOneWidget);
      expect(find.byTooltip('Text size'), findsOneWidget);
      expect(find.text('Next chapter'), findsNothing);
      await tester.tap(find.byTooltip('Jump to heading'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Schneider').last);
      await tester.pumpAndSettle();
      expect(find.text('Detail'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      for (final book in [IllustratedBook.abb, IllustratedBook.underframe]) {
        final tile = find.text(book.en);
        await tester.scrollUntilVisible(
          tile,
          100,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(tile, findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );
}
