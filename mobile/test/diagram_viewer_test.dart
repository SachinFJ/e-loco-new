import 'package:blank_app_name/diagram_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const viewer = MaterialApp(
    home: DiagramViewer(
      locale: 'en',
      image: ColoredBox(color: Colors.white),
    ),
  );

  testWidgets('Zoom buttons animate in either direction and fit the diagram', (
    tester,
  ) async {
    await tester.pumpWidget(viewer);
    expect(find.text('100%'), findsOneWidget);

    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final transform = tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer))
        .transformationController!;
    expect(transform.value.getMaxScaleOnAxis(), inExclusiveRange(1, 1.5));

    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pumpAndSettle();
    expect(find.text('225%'), findsOneWidget);

    await tester.tap(find.byTooltip('Zoom out'));
    await tester.pumpAndSettle();
    expect(find.text('150%'), findsOneWidget);

    await tester.tap(find.byTooltip('Fit to screen'));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(transform.value.getTranslation().length, 0);
  });

  testWidgets('A diagram accepts pinch and double-tap in the same viewer', (
    tester,
  ) async {
    await tester.pumpWidget(viewer);
    final area = find.byType(InteractiveViewer);
    final transform = tester
        .widget<InteractiveViewer>(area)
        .transformationController!;
    final center = tester.getCenter(area);
    final first = await tester.startGesture(center - const Offset(40, 0));
    final second = await tester.startGesture(center + const Offset(40, 0));
    await first.moveBy(const Offset(-50, 0));
    await second.moveBy(const Offset(50, 0));
    await tester.pump();
    expect(transform.value.getMaxScaleOnAxis(), greaterThan(1));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();

    final focalPoint = center + const Offset(70, 30);
    Future<void> doubleTap() async {
      await tester.tapAt(focalPoint);
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(focalPoint);
      await tester.pumpAndSettle();
    }

    await doubleTap();
    expect(find.text('100%'), findsOneWidget);
    await doubleTap();
    expect(find.text('200%'), findsOneWidget);
    expect(
      transform.toScene(focalPoint - tester.getTopLeft(area)),
      focalPoint - tester.getTopLeft(area),
    );
  });
}
