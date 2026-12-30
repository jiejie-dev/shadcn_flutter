import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final modal in [true, false]) {
    for (final consume in [true, false]) {
      for (final dismiss in [true, false]) {
        testWidgets('stack modal=$modal consume=$consume dismiss=$dismiss', (
          t,
        ) async {
          int taps = 0;
          await t.pumpWidget(
            ShadcnApp(
              home: DrawerOverlay(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: GestureDetector(
                    onTap: () => taps++,
                    child: const Text('outside'),
                  ),
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          final ctx = t.element(find.text('outside'));
          const h = SheetOverlayHandler();
          final first = h.show<String>(
            context: ctx,
            alignment: Alignment.topLeft,
            consumeOutsideTaps: false,
            modal: modal,
            builder: (_) =>
                const SizedBox(width: 100, height: 60, child: Text('one')),
          );
          await t.pumpAndSettle();
          final key = GlobalKey<OverlayHandlerStateMixin>();
          final second = h.show<String>(
            key: key,
            context: ctx,
            alignment: Alignment.topLeft,
            consumeOutsideTaps: consume,
            modal: modal,
            barrierDismissable: dismiss,
            builder: (_) =>
                const SizedBox(width: 100, height: 60, child: Text('two')),
          );
          await t.pumpAndSettle();
          Future<void> outside() async {
            await t.tapAt(t.getCenter(find.text('outside')));
            await t.pumpAndSettle();
          }

          await outside();
          expect(first.isCompleted, isFalse);
          expect(second.isCompleted, dismiss);
          expect(taps, consume ? 0 : 1);
          if (!dismiss) {
            key.currentState!.closeWithResult('saved');
            await t.pumpAndSettle();
            expect(await second.future, 'saved');
          }
          await outside();
          expect(first.isCompleted, isTrue);
          expect(taps, consume ? 1 : 2);
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
