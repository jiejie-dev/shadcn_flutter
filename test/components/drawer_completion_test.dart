import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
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
          expect(results, [null]);
        } else if (mode == 'remove') {
          handle.remove();
          handle.remove();
        }
        handle.dispose();
        handle.remove();
        await t.pumpAndSettle();
        expect(results, [withResult ? 'saved' : null]);
        expect(closed, withResult || mode == 'closing' ? 2 : 0);
        expect(exits, 1);
        expect(find.text('panel'), findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  }
}
