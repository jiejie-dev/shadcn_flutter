import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final mode in [
    'default',
    'fixed',
    'popover',
    'replace',
    'dispose',
    'reuse',
    'switch',
  ]) {
    testWidgets('HoverCard owns only its active overlay $mode', (t) async {
      final controller = PopoverController(), other = PopoverController();
      final phase = ValueNotifier(0);
      addTearDown(phase.dispose);
      addTearDown(other.dispose);
      if (mode != 'dispose') addTearDown(controller.dispose);
      await t.pumpWidget(
        ShadcnApp(
          home: Column(
            children: [
              const Text('other'),
              Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: phase,
                  builder: (ctx, i, _) => i == 2
                      ? const SizedBox()
                      : HoverCard(
                          controller: i == 1 ? other : controller,
                          wait: const Duration(milliseconds: 50),
                          debounce: const Duration(milliseconds: 200),
                          handler: mode == 'fixed'
                              ? const FixedTooltipOverlayHandler()
                              : mode == 'popover'
                              ? const PopoverOverlayHandler()
                              : null,
                          hoverBuilder: (_) => const Text('bubble'),
                          child: const Text('target'),
                        ),
                ),
              ),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      await mouse.moveTo(t.getCenter(find.text('target')));
      await t.pump(const Duration(milliseconds: 65));
      await t.pump();
      expect(find.text('bubble'), findsOneWidget);
      if (['default', 'fixed', 'popover'].contains(mode)) {
        for (var i = 0; i < 12; i++) {
          await t.pump(const Duration(milliseconds: 100));
          expect(controller.hasOpenPopover, isTrue);
        }
        await mouse.moveTo(t.getCenter(find.text('bubble')));
        await t.pump(const Duration(milliseconds: 500));
        expect(controller.hasOpenPopover, isTrue);
      }
      await mouse.moveTo(const Offset(100, 300));
      await t.pump();
      if (mode == 'switch') phase.value = 1;
      if (mode == 'dispose' || mode == 'reuse') phase.value = 2;
      await t.pump();
      if (mode == 'dispose') controller.dispose();
      final reuse = ['reuse', 'replace', 'switch'].contains(mode);
      if (reuse) {
        (mode == 'switch' ? other : controller).show(
          handler: const PopoverOverlayHandler(),
          context: t.element(find.text('other')),
          alignment: Alignment.topLeft,
          builder: (_) => const Text('new'),
        );
      }
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(find.text('bubble'), findsNothing);
      expect(find.text('new'), reuse ? findsOneWidget : findsNothing);
      await mouse.removePointer();
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
