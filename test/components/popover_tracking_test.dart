import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../test_helper.dart';

void main() {
  testWidgets('popover follows layout changes without driving idle frames',
      (tester) async {
    final anchor = GlobalKey();
    final overlay = GlobalKey<PopoverOverlayWidgetState>();
    final rect = ValueNotifier(const Rect.fromLTWH(40, 60, 80, 30));
    addTearDown(rect.dispose);
    var updates = 0;
    await tester.pumpWidget(SimpleApp(
      child: Stack(children: [
        ValueListenableBuilder<Rect>(
          valueListenable: rect,
          builder: (_, bounds, child) => Positioned(
            left: bounds.left,
            top: bounds.top,
            width: bounds.width,
            height: bounds.height,
            child: SizedBox(key: anchor),
          ),
        ),
        Builder(
          builder: (_) => PopoverOverlayWidget(
            key: overlay,
            anchorContext: anchor.currentContext!,
            alignment: Alignment.topLeft,
            anchorAlignment: Alignment.topLeft,
            position: Offset.zero,
            animation: const AlwaysStoppedAnimation(1.0),
            onTickFollow: (_) => updates++,
            builder: (_) => const SizedBox.square(dimension: 20),
          ),
        ),
      ]),
    ));
    Future<void> settle() async {
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
    }

    await settle();
    final state = overlay.currentState!;
    expect(state.position, tester.getTopLeft(find.byKey(anchor)));
    final initialUpdates = updates;
    await tester.pump();
    expect(updates, initialUpdates);
    expect(tester.binding.hasScheduledFrame, isFalse);

    rect.value = rect.value.shift(const Offset(12, 16));
    await settle();
    expect(state.position, tester.getTopLeft(find.byKey(anchor)));
    expect(updates, initialUpdates + 1);

    // Resize without changing the top-left anchor.
    rect.value = const Rect.fromLTWH(52, 76, 140, 30);
    await settle();
    expect(state.anchorSize, rect.value.size);
    expect(updates, initialUpdates + 2);

    state.follow = false;
    final fixed = state.position;
    rect.value = rect.value.shift(const Offset(20, 30));
    await settle();
    expect(state.position, fixed);
    state.follow = true;
    await settle();
    expect(state.position, tester.getTopLeft(find.byKey(anchor)));
    expect(updates, initialUpdates + 3);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
