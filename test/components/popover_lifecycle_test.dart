import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final handler in const [
    PopoverOverlayHandler(),
    FixedTooltipOverlayHandler(),
  ]) {
    for (final mode in [
      'immediate',
      'beforeBuild',
      'dispose',
      'mountedDispose',
      'double',
      'timing',
      'replace',
      'remove',
      'later',
      'result',
      'firstFrame',
      'zero',
    ]) {
      testWidgets('${handler.runtimeType} closes exactly once $mode', (
        t,
      ) async {
        final c = PopoverController();
        await t.pumpWidget(
          const ShadcnApp(home: Center(child: Text('anchor'))),
        );
        await t.pumpAndSettle();
        final values = <String?>[];
        void show() => c
            .show<String>(
              context: t.element(find.text('anchor')),
              alignment: Alignment.topLeft,
              handler: handler,
              showDuration: mode == 'zero'
                  ? Duration.zero
                  : const Duration(milliseconds: 900),
              hideDuration: mode == 'zero'
                  ? Duration.zero
                  : const Duration(milliseconds: 60),
              builder: (_) => const Text('popup'),
            )
            .then(values.add);
        show();
        final x = c.openPopovers.single;
        var animations = 0;
        x.entry.animationFuture.then((_) {
          animations++;
        });
        switch (mode) {
          case 'replace':
            show();
            await t.pumpAndSettle();
            c.close();
          case 'beforeBuild':
            c.close();
          case 'dispose':
            c.dispose();
          default:
            await t.pump();
            if (mode == 'firstFrame') {
              c.close();
              break;
            }
            await t.pump(const Duration(milliseconds: 150));
            if (mode == 'timing') {
              final w = t.widget<PopoverOverlayWidget>(
                find.byType(PopoverOverlayWidget),
              );
              expect(w.animation.value, inExclusiveRange(0.0, 1.0));
            }
            await t.pumpAndSettle();
            switch (mode) {
              case 'double':
                c.close();
                x.close(true);
                x.close(true);
              case 'remove':
                x.remove();
                x.remove();
                x.entry.dispose();
              case 'mountedDispose':
                c.dispose();
              case 'immediate':
                c.close(true);
              case 'later':
                c.closeLater();
              case 'result':
                x.currentState!.closeWithResult('ok');
                x.close(true);
              default:
                c.close();
                await t.pump();
                await t.pump(const Duration(milliseconds: 150));
                expect(x.entry.isAnimationCompleted, isTrue);
            }
        }
        await t.pumpAndSettle();
        await t.idle();
        expect(x.entry.isCompleted, isTrue);
        expect(x.entry.isAnimationCompleted, isTrue);
        expect(animations, 1);
        expect(
          values,
          mode == 'replace' ? [null, null] : [mode == 'result' ? 'ok' : null],
        );
        expect(find.text('popup'), findsNothing);
        expect(c.hasOpenPopover, isFalse);
        expect(t.takeException(), isNull);
        if (mode != 'dispose' && mode != 'mountedDispose') c.dispose();
      });
    }
  }
}
