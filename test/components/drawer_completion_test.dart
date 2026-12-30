import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final mode in [
    'key',
    'later',
    'stack',
    'stackDismiss',
    'modal',
    'raw',
    'sameKey',
  ]) {
    testWidgets('sheet overlay contract $mode', (t) async {
      var taps = 0;
      final controller = PopoverController();
      addTearDown(controller.dispose);
      await t.pumpWidget(
        ShadcnApp(
          home: DrawerOverlay(
            child: Align(
              alignment: Alignment.topCenter,
              child: GestureDetector(
                onTap: () => taps++,
                child: const Text('anchor'),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final ctx = t.element(find.text('anchor'));
      final results = <String?>[];
      final key = GlobalKey<OverlayHandlerStateMixin>();
      if (mode.startsWith('stack')) {
        openSheetOverlay<String>(
          context: ctx,
          position: OverlayPosition.bottom,
          builder: (_) => const SizedBox(height: 80, child: Text('one')),
        );
        await t.pumpAndSettle();
      }
      Widget panel(BuildContext _) =>
          const SizedBox(height: 80, child: Text('two'));
      void open() {
        controller
            .show<String>(
              key: key,
              context: ctx,
              alignment: Alignment.center,
              handler: const SheetOverlayHandler(),
              builder: panel,
            )
            .then(results.add);
      }

      if (mode == 'raw') {
        openRawDrawer<String>(
          context: ctx,
          position: OverlayPosition.bottom,
          modal: false,
          barrierDismissible: false,
          builder: (context, a, b, c, d) => panel(context),
        ).future.then(results.add);
      } else if (mode == 'key' || mode == 'later' || mode == 'sameKey') {
        open();
      } else {
        const SheetOverlayHandler()
            .show<String>(
              key: key,
              context: ctx,
              alignment: Alignment.center,
              modal: mode != 'modal',
              consumeOutsideTaps: mode != 'modal',
              barrierDismissable: mode == 'stackDismiss',
              builder: panel,
            )
            .future
            .then(results.add);
      }
      await t.pumpAndSettle();
      expect(find.text('two'), findsOneWidget);
      if (mode == 'later') {
        controller.closeLater();
        expect(controller.hasMountedPopover, isTrue);
        await t.pumpAndSettle();
        expect(results, [null]);
        expect(controller.hasMountedPopover, isFalse);
      } else if (mode == 'key' || mode == 'sameKey') {
        if (mode == 'sameKey') {
          controller.closeLater();
          open();
          await t.pumpAndSettle();
          expect(results, [null]);
          expect(find.text('two'), findsOneWidget);
        }
        final current = controller.openPopovers.single.currentState;
        expect(current, isNotNull);
        expect(current, same(key.currentState));
        current!.closeWithResult('ok');
        await t.pumpAndSettle();
        expect(results.last, 'ok');
      } else {
        await t.tapAt(t.getCenter(find.text('anchor')));
        await t.pumpAndSettle();
        expect(taps, mode == 'modal' || mode == 'raw' ? 1 : 0);
        expect(results, [if (mode == 'stackDismiss') null]);
        if (mode.startsWith('stack')) expect(find.text('one'), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
  for (final sheet in [true, false]) {
    for (final mode in ['ticker', 'covered', 'during']) {
      testWidgets('drawer close while muted sheet=$sheet $mode', (t) async {
        final tick = ValueNotifier(true);
        addTearDown(tick.dispose);
        await t.pumpWidget(
          ShadcnApp(
            home: ValueListenableBuilder<bool>(
              valueListenable: tick,
              builder: (_, enabled, child) =>
                  TickerMode(enabled: enabled, child: child!),
              child: const DrawerOverlay(child: Center(child: Text('anchor'))),
            ),
          ),
        );
        await t.pumpAndSettle();
        final anchor = t.element(find.text('anchor'));
        final open = sheet
            ? openSheetOverlay<String>
            : openDrawerOverlay<String>;
        final handle = open(
          context: anchor,
          position: OverlayPosition.bottom,
          builder: (_) => const SizedBox(height: 80, child: Text('panel')),
        );
        final results = <String?>[];
        handle.future.then(results.add);
        await t.pumpAndSettle();
        final ctx = t.element(find.text('panel'));
        var done = 0;
        void close() {
          closeDrawer(ctx, 'saved').then((_) => done++);
        }

        if (mode == 'during') {
          close();
          await t.pump();
        }
        if (mode == 'covered') {
          Navigator.of(anchor).push(
            PageRouteBuilder<void>(
              pageBuilder: (_, a, b) => const Text('cover'),
            ),
          );
        } else {
          tick.value = false;
        }
        await t.pumpAndSettle();
        if (mode != 'during') close();
        await t.pumpAndSettle();
        expect(done, 1);
        expect(results, ['saved']);
        expect(handle.isAnimationCompleted, isTrue);
        tick.value = true;
        if (mode == 'covered') Navigator.of(anchor).pop();
        await t.pumpAndSettle();
        expect(results, ['saved']);
        expect(find.text('panel'), findsNothing);
      });
    }
  }
  for (final sheet in [true, false]) {
    for (final mode in [
      'dispose',
      'remove',
      'result',
      'host',
      'beforeMount',
      'closing',
      'interrupted',
    ]) {
      testWidgets('drawer completion sheet=$sheet mode=$mode', (t) async {
        await t.pumpWidget(
          const ShadcnApp(
            home: DrawerOverlay(child: Center(child: Text('anchor'))),
          ),
        );
        await t.pumpAndSettle();
        final ctx = t.element(find.text('anchor'));
        final open = sheet
            ? openSheetOverlay<String>
            : openDrawerOverlay<String>;
        final animation = mode == 'interrupted'
            ? AnimationController(
                vsync: t,
                duration: const Duration(milliseconds: 350),
                value: 1,
              )
            : null;
        if (animation != null) addTearDown(animation.dispose);
        final handle = open(
          animationController: animation,
          context: ctx,
          position: OverlayPosition.bottom,
          builder: (_) => const Text('panel'),
        );
        final results = <String?>[];
        var exits = 0;
        handle.future.then(results.add);
        handle.animationFuture.then((_) {
          exits++;
        });
        if (mode != 'beforeMount') {
          await t.pumpAndSettle();
          expect(find.text('panel'), findsOneWidget);
        }
        var closed = 0;
        final withResult = mode == 'result' || mode == 'interrupted';
        if (withResult || mode == 'closing') {
          final panel = t.element(find.text('panel'));
          closeDrawer(panel, 'saved').then((_) => closed++);
          closeDrawer(panel, 'ignored').then((_) => closed++);
          animation?.stop();
          if (withResult) {
            await t.pumpAndSettle();
            expect(results, ['saved']);
          }
        }
        if (mode == 'host' || mode == 'beforeMount' || mode == 'closing') {
          await t.pumpWidget(const SizedBox());
          await t.pumpAndSettle();
          expect(results, [mode == 'closing' ? 'saved' : null]);
        } else if (mode == 'remove') {
          handle.remove();
          handle.remove();
        }
        handle.dispose();
        handle.remove();
        await t.pumpAndSettle();
        expect(results, [withResult || mode == 'closing' ? 'saved' : null]);
        expect(closed, withResult || mode == 'closing' ? 2 : 0);
        expect(exits, 1);
        expect(find.text('panel'), findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  }
}
