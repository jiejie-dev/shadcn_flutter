import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

/// Time a real, open popover across unrelated updates and scale changes.
/// Setup, final layout verification and teardown are outside the sample.
Future<int> measureAnchorFrames(WidgetTester tester) async {
  final link = LayerLink();
  final frame = ValueNotifier(0);
  await tester.pumpWidget(
    ShadcnApp(
      home: Stack(
        children: [
          Positioned(
            left: 100,
            top: 100,
            child: ValueListenableBuilder<int>(
              valueListenable: frame,
              builder: (_, i, child) => Transform.scale(
                scale: i.isEven ? 1.5 : 1,
                alignment: Alignment.topLeft,
                child: child,
              ),
              child: CompositedTransformTarget(
                link: link,
                child: const SizedBox(
                  width: 80,
                  height: 32,
                  child: Text('leader'),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: SizedBox(
              width: 90,
              height: 36,
              child: ValueListenableBuilder<int>(
                valueListenable: frame,
                builder: (_, i, _) => Text('frame $i'),
              ),
            ),
          ),
        ],
      ),
    ),
  );
  await tester.pumpAndSettle();
  final popup = const PopoverOverlayHandler().show(
    context: tester.element(find.text('leader')),
    layerLink: link,
    alignment: Alignment.topLeft,
    anchorAlignment: Alignment.bottomLeft,
    widthConstraint: PopoverConstraint.anchorFixedSize,
    showDuration: Duration.zero,
    builder: (_) => const SizedBox(height: 40, child: Text('panel')),
  );
  try {
    await tester.pumpAndSettle();
    final watch = Stopwatch()..start();
    for (var i = 1; i <= 30; i++) {
      frame.value = i;
      await tester.pump(const Duration(milliseconds: 16));
    }
    watch.stop();
    await tester.pumpAndSettle();
    expect(tester.getSize(find.text('panel')).width, 120);
    expect(
      tester.getTopLeft(find.text('panel')),
      tester.getBottomLeft(find.text('leader')),
    );
    return watch.elapsedMicroseconds;
  } finally {
    popup.remove();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    frame.dispose();
  }
}
