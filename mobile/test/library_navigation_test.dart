import 'package:blank_app_name/design.dart';
import 'package:blank_app_name/reader.dart';
import 'package:blank_app_name/state.dart';
import 'package:blank_app_name/tsd.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final locale in ['en', 'hi']) {
    testWidgets('Library tabs and fault lookup on narrow screens ($locale)', (
      tester,
    ) async {
      final state = AppState()..locale = locale;
      addTearDown(state.dispose);
      await tester.binding.setSurfaceSize(const Size(320, 670));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          theme: tsdTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(1.4)),
            child: child!,
          ),
          home: LibraryScreen(state: state),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String en, String hi) async {
        final f = find.text(state.label(en, hi));
        if (f.evaluate().isEmpty) {
          await tester.drag(find.byType(ListView).first, const Offset(0, 500));
          await tester.pumpAndSettle();
        }
        await Scrollable.ensureVisible(tester.element(f.first), alignment: 0.5);
        await tester.pumpAndSettle();
        await tester.tap(f.first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await tap('All books', 'सभी किताबें');
      for (final book in IllustratedBook.values) {
        // The single-article guide only appears after its text is available.
        expect(
          find.text(book.title(locale)),
          book == IllustratedBook.mcbReset ? findsNothing : findsOneWidget,
        );
      }
      await tap('Profile', 'प्रोफ़ाइल');
      expect(find.text('CMS ID'), findsOneWidget);
      await tap('Home', 'होम');
      await tap('Search by fault code or topic', 'फ़ॉल्ट कोड या विषय खोजें');
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      await tester.enterText(find.byType(TextField), 'F0101P1');
      await tester.pump(const Duration(milliseconds: 250));
      await tap('Home', 'होम');
      await tap('Search', 'खोजें');
      expect(find.text('F0101P1'), findsOneWidget);
      await tap('Home', 'होम');
      await tap('Three Phase', 'तीन फेज़');
      await tap('Search by Fault No.', 'फ़ॉल्ट नंबर से खोजें');
      expect(find.byType(TextField), findsOneWidget);
    });
  }
}
