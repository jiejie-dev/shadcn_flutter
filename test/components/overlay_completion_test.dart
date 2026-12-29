import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  late PopoverController controller;
  late BuildContext anchor;
  late List<String?> results;
  Future<void> mount(WidgetTester t) async {
    controller = PopoverController();
    results = [];
    addTearDown(controller.dispose);
    await t.pumpWidget(const ShadcnApp(home: Center(child: Text('anchor'))));
    await t.pumpAndSettle();
    anchor = t.element(find.text('anchor'));
  }

  Popover show(
    OverlayHandler handler, {
    GlobalKey<OverlayHandlerStateMixin>? key,
    String text = 'popup',
  }) {
    controller
        .show<String>(
          context: anchor,
          alignment: Alignment.topLeft,
          handler: handler,
          key: key,
          hideDuration: const Duration(milliseconds: 120),
          builder: (_) => Center(child: Text(text)),
        )
        .then(results.add);
    return controller.openPopovers.single;
  }

  for (final handler in const [
    PopoverOverlayHandler(),
    FixedTooltipOverlayHandler(),
  ]) {
    for (final withResult in [false, true]) {
      testWidgets(
        '${handler.runtimeType} exits while covered result=$withResult',
        (t) async {
          await mount(t);
          final popup = show(handler);
          var exits = 0;
          popup.entry.animationFuture.then((_) {
            exits++;
          });
          await t.pumpAndSettle();
          final cover = OverlayEntry(
            opaque: true,
            builder: (_) => const SizedBox.expand(),
          );
          Overlay.of(anchor, rootOverlay: true).insert(cover);
          await t.pumpAndSettle();
          expect(controller.hasOpenPopover, isTrue);
          expect(results, isEmpty);
          if (withResult) {
            popup.currentState!.closeWithResult('done');
          } else {
            controller.close();
          }
          await t.pumpAndSettle();
          expect(results, [withResult ? 'done' : null]);
          expect(exits, 1);
          expect(controller.hasMountedPopover, isFalse);
          cover.remove();
          cover.dispose();
          await t.pumpAndSettle();
          expect(find.text('popup'), findsNothing);
          expect(exits, 1);
          expect(t.takeException(), isNull);
        },
      );
    }
  }

  for (final handler in const [
    PopoverOverlayHandler(),
    FixedTooltipOverlayHandler(),
    DialogOverlayHandler(),
    FullScreenDialogOverlayHandler(),
  ]) {
    if (handler is PopoverOverlayHandler ||
        handler is FixedTooltipOverlayHandler) {
      testWidgets('${handler.runtimeType} resets imperative layout on reopen', (
        t,
      ) async {
        await mount(t);
        final key = GlobalKey<OverlayHandlerStateMixin>();
        final first = show(handler, key: key);
        await t.pumpAndSettle();
        final state = first.currentState as PopoverOverlayWidgetState;
        final oldOffset = state.offset;
        final oldAlignment = state.alignment;
        final oldFollow = state.follow;
        controller.offset = const Offset(80, 0);
        controller.alignment = Alignment.bottomRight;
        controller.follow = !oldFollow;
        await t.pumpAndSettle();
        expect(state.offset, const Offset(80, 0));
        final next = show(handler, key: key, text: 'second');
        await t.pumpAndSettle();
        final current = next.currentState as PopoverOverlayWidgetState;
        expect(current.offset, oldOffset);
        expect(current.alignment, oldAlignment);
        expect(current.follow, oldFollow);
        controller.offset = const Offset(8, 8);
        controller.offset = null;
        await t.pumpAndSettle();
        expect(current.offset, isNull);
        controller.close(true);
        await t.pumpAndSettle();
        expect(results, [null, null]);
      });
    }
    for (final action in ['immediate', 'later', 'result', 'replaceTwice']) {
      testWidgets('${handler.runtimeType} same frame key reuse $action', (
        t,
      ) async {
        await mount(t);
        final key = GlobalKey<OverlayHandlerStateMixin>();
        final first = show(handler, key: key);
        await t.pumpAndSettle();
        expect(first.currentState, isNotNull);
        if (action == 'later') controller.closeLater();
        final second = show(handler, key: key, text: 'second');
        if (action == 'immediate') controller.close(true);
        if (action == 'result') expect(second.currentState, isNull);
        if (action == 'replaceTwice') show(handler, key: key, text: 'third');
        await t.pumpAndSettle();
        final twice = action == 'replaceTwice';
        expect(results, [null, if (twice || action == 'immediate') null]);
        if (action != 'immediate') {
          expect(find.text(twice ? 'third' : 'second'), findsOneWidget);
          controller.openPopovers.single.currentState!.closeWithResult('saved');
          await t.pumpAndSettle();
          expect(results, [null, if (twice) null, 'saved']);
        }
        expect(find.text('second'), findsNothing);
        expect(controller.hasOpenPopover, isFalse);
        expect(controller.hasMountedPopover, isFalse);
        expect(t.takeException(), isNull);
      });
    }
    for (final closing in [false, true]) {
      testWidgets(
        '${handler.runtimeType} reopens the same key closing=$closing',
        (t) async {
          await mount(t);
          final key = GlobalKey<OverlayHandlerStateMixin>();
          final first = show(handler, key: key);
          await t.pumpAndSettle();
          if (closing) {
            first.currentState!.closeWithResult('done');
            await t.pump();
          }
          final second = show(handler, key: key, text: 'again');
          expect(first.currentState, isNull);
          first.closeLater();
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(first.entry.isAnimationCompleted, isTrue);
          expect(results, [closing ? 'done' : null]);
          expect(find.text('again'), findsOneWidget);
          expect(first.currentState, isNull);
          await first.close(true);
          first.closeLater();
          await t.pumpAndSettle();
          expect(second.entry.isCompleted, isFalse);
          second.currentState!.closeWithResult('next');
          await t.pumpAndSettle();
          expect(results, [closing ? 'done' : null, 'next']);
          expect(controller.hasMountedPopover, isFalse);
        },
      );
    }
  }

  testWidgets('manual dialog completer keeps a typed future and exposes exit', (
    t,
  ) async {
    await mount(t);
    final route = DialogRoute<String?>(
      context: anchor,
      alignment: Alignment.center,
      transitionBuilder: (_, _, _, child) => child,
      builder: (_) => const Text('manual'),
    );
    final entry = DialogOverlayCompleter<String?>(route);
    final Future<String?> result = entry.future;
    Navigator.of(anchor).push(route);
    await t.pumpAndSettle();
    expect(entry.isCompleted, isFalse);
    expect(entry.isAnimationCompleted, isFalse);
    entry.remove();
    await t.pumpAndSettle();
    expect(await result, isNull);
    expect(entry.isCompleted, isTrue);
    expect(entry.isAnimationCompleted, isTrue);
    entry.dispose();
    expect(t.takeException(), isNull);
  });

  for (final handler in const [
    DialogOverlayHandler(),
    FullScreenDialogOverlayHandler(),
  ]) {
    for (final mounted in [false, true]) {
      testWidgets(
        '${handler.runtimeType} resolves when Navigator is removed mounted=$mounted',
        (t) async {
          await mount(t);
          final popup = show(handler);
          if (mounted) await t.pumpAndSettle();
          await t.pumpWidget(const SizedBox.shrink());
          await t.pumpAndSettle();
          expect(results, [null]);
          expect(popup.entry.isCompleted, isTrue);
          expect(popup.entry.isAnimationCompleted, isTrue);
          expect(controller.hasOpenPopover, isFalse);
          expect(controller.hasMountedPopover, isFalse);
          popup.remove();
          expect(t.takeException(), isNull);
        },
      );
    }
    testWidgets(
      '${handler.runtimeType} closes a covered route with its result',
      (t) async {
        await mount(t);
        final popup = show(handler);
        await t.pumpAndSettle();
        final navigator = Navigator.of(anchor, rootNavigator: true);
        navigator.push(
          DialogRoute<void>(
            context: anchor,
            alignment: Alignment.center,
            transitionBuilder: (_, _, _, child) => child,
            builder: (_) => const Text('cover'),
          ),
        );
        await t.pumpAndSettle();
        popup.currentState!.closeWithResult('underlying');
        await t.pumpAndSettle();
        expect(results, ['underlying']);
        expect(popup.entry.isAnimationCompleted, isTrue);
        expect(find.text('cover'), findsOneWidget);
        navigator.pop();
        await t.pumpAndSettle();
        expect(find.text('popup'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );

    for (final mode in [
      'cancel',
      'outside',
      'immediate',
      'result',
      'later',
      'beforeMount',
    ]) {
      testWidgets('${handler.runtimeType} typed dialog $mode', (t) async {
        await mount(t);
        final popup = show(handler);
        var exits = 0;
        popup.entry.animationFuture.then((_) {
          exits++;
        });
        if (mode != 'beforeMount') {
          await t.pumpAndSettle();
          expect(find.text('popup'), findsOneWidget);
          expect(controller.hasOpenPopover, isTrue);
          expect(controller.hasMountedPopover, isTrue);
          expect(popup.entry.isCompleted, isFalse);
          expect(popup.entry.isAnimationCompleted, isFalse);
        }
        switch (mode) {
          case 'outside':
            Navigator.of(anchor, rootNavigator: true).pop();
          case 'result':
            popup.currentState!.closeWithResult('done');
          case 'later':
            controller.closeLater();
          default:
            controller.close(mode == 'immediate');
        }
        await t.pump();
        if (mode == 'immediate') expect(find.text('popup'), findsNothing);
        if (mode == 'cancel' || mode == 'result') {
          expect(controller.hasOpenPopover, isFalse);
          expect(controller.hasMountedPopover, isTrue);
          expect(exits, 0);
        }
        await t.pumpAndSettle();
        expect(results, [mode == 'result' ? 'done' : null]);
        expect(exits, 1);
        expect(controller.hasOpenPopover, isFalse);
        expect(controller.hasMountedPopover, isFalse);
        expect(find.text('popup'), findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  }
}
