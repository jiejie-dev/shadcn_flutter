import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final instant in [false, true]) {
    testWidgets('passive tooltip preserves anchor taps instant=$instant', (
      t,
    ) async {
      var taps = 0;
      final target = GestureDetector(
        onTap: () => taps++,
        child: const Text('button'),
      );
      Widget tip(BuildContext _) => const Text('hint');
      await t.pumpWidget(
        ShadcnApp(
          home: Center(
            child: instant
                ? InstantTooltip(tooltipBuilder: tip, child: target)
                : Tooltip(tooltip: tip, child: target),
          ),
        ),
      );
      await t.pumpAndSettle();
      final mouse = await t.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);
      await mouse.moveTo(t.getCenter(find.text('button')));
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(find.text('hint'), findsOneWidget);
      await t.tap(find.text('button'));
      await t.pumpAndSettle();
      expect(taps, 1);
    });
  }
  for (final handler in [
    const PopoverOverlayHandler(),
    const FixedTooltipOverlayHandler(),
  ]) {
    for (final modal in [false, true]) {
      for (final dismiss in [false, true]) {
        for (final consume in [false, true]) {
          testWidgets(
            '${handler.runtimeType} ${modal ? 'modal' : 'nonmodal'} dismiss=$dismiss consume=$consume',
            (t) async {
              var taps = 0;
              await t.pumpWidget(
                ShadcnApp(
                  home: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topLeft,
                        child: GestureDetector(
                          onTap: () => taps++,
                          child: const Text('outside'),
                        ),
                      ),
                      const Center(child: Text('anchor')),
                    ],
                  ),
                ),
              );
              await t.pumpAndSettle();
              final entry = handler.show<String>(
                context: t.element(find.text('anchor')),
                alignment: Alignment.center,
                builder: (_) => const Text('body'),
                modal: modal,
                barrierDismissable: dismiss,
                consumeOutsideTaps: consume,
              );
              await t.pumpAndSettle();
              await t.tap(find.text('outside'));
              await t.pumpAndSettle();
              expect(taps, consume ? 0 : 1);
              expect(entry.isCompleted, dismiss);
              expect(
                find.text('body'),
                dismiss ? findsNothing : findsOneWidget,
              );
              entry.remove();
              await t.pumpAndSettle();
            },
          );
        }
      }
    }
    for (final mode in ['link', 'detach', 'fixed']) {
      testWidgets('${handler.runtimeType} anchor $mode', (t) async {
        final phase = ValueNotifier(0);
        final link = LayerLink();
        final key = GlobalKey<OverlayHandlerStateMixin>();
        addTearDown(phase.dispose);
        var taps = 0;
        await t.pumpWidget(
          ShadcnApp(
            home: Stack(
              children: [
                const Center(child: Text('independent')),
                ValueListenableBuilder<int>(
                  valueListenable: phase,
                  builder: (_, i, _) => Positioned(
                    top: 90,
                    left: 120.0 + i * 50,
                    child: i == 2
                        ? const SizedBox()
                        : CompositedTransformTarget(
                            link: link,
                            child: const Text('anchor'),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
        await t.pumpAndSettle();
        final anchor = find.text('anchor');
        final entry = handler.show<String>(
          context: t.element(
            mode == 'link' ? find.text('independent') : anchor,
          ),
          key: key,
          layerLink: mode == 'link' ? link : null,
          position: mode == 'fixed' ? const Offset(130, 100) : null,
          alignment: Alignment.topLeft,
          anchorAlignment: Alignment.bottomLeft,
          offset: const Offset(4, 8),
          builder: (_) =>
              GestureDetector(onTap: () => taps++, child: const Text('body')),
        );
        await t.pumpAndSettle();
        if (mode == 'link') {
          expect(
            (key.currentState as PopoverOverlayWidgetState).layerLink,
            same(link),
          );
          for (final i in [0, 1]) {
            phase.value = i;
            await t.pumpAndSettle();
            expect(
              t.getTopLeft(find.text('body')),
              t.getBottomLeft(anchor) + const Offset(4, 8),
            );
            await t.tap(find.text('body'));
            expect(taps, i + 1);
          }
        }
        phase.value = 2;
        await t.pumpAndSettle();
        expect(entry.isCompleted, mode != 'fixed');
        expect(
          find.text('body'),
          mode == 'fixed' ? findsOneWidget : findsNothing,
        );
        entry.remove();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }
  for (final mode in ['immediate', 'remove', 'reuse', 'dispose', 'host']) {
    testWidgets('sheet first result survives $mode', (t) async {
      final ctrl = PopoverController();
      final key = GlobalKey<OverlayHandlerStateMixin>();
      await t.pumpWidget(
        const ShadcnApp(
          home: DrawerOverlay(child: Center(child: Text('anchor'))),
        ),
      );
      await t.pumpAndSettle();
      final ctx = t.element(find.text('anchor'));
      final results = <String?>[];
      void open() {
        ctrl
            .show<String>(
              key: key,
              context: ctx,
              handler: const SheetOverlayHandler(),
              alignment: Alignment.topLeft,
              builder: (_) => const SizedBox(height: 70, child: Text('panel')),
            )
            .then(results.add);
      }

      open();
      await t.pumpAndSettle();
      final panel = key.currentState!;
      final done = panel.closeWithResult('saved');
      panel.closeWithResult('ignored');
      switch (mode) {
        case 'immediate':
          panel.close(true);
        case 'remove':
          ctrl.close(true);
        case 'reuse':
          open();
        case 'dispose':
          ctrl.dispose();
        case 'host':
          await t.pumpWidget(const SizedBox());
      }
      await t.pumpAndSettle();
      expect(results, ['saved']);
      await done;
      if (mode == 'reuse') {
        expect(find.text('panel'), findsOneWidget);
        key.currentState!.closeWithResult('second');
        await t.pumpAndSettle();
        expect(results, ['saved', 'second']);
      }
      if (mode != 'dispose') ctrl.dispose();
      expect(t.takeException(), isNull);
    });
  }
}
