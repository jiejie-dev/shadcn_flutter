import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final modal in [false, true]) {
    for (final consume in [false, true]) {
      for (final dismiss in [false, true]) {
        testWidgets('sheet modal=$modal consume=$consume dismiss=$dismiss', (
          t,
        ) async {
          var taps = 0;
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
          final outside = find.text('outside');
          final key = GlobalKey<OverlayHandlerStateMixin>();
          final entry = const SheetOverlayHandler().show<String>(
            context: t.element(outside),
            key: key,
            alignment: Alignment.topLeft,
            modal: modal,
            consumeOutsideTaps: consume,
            barrierDismissable: dismiss,
            builder: (_) =>
                const SizedBox(width: 150, height: 60, child: Text('panel')),
          );
          await t.pumpAndSettle();
          await t.tap(find.text('panel'));
          await t.pumpAndSettle();
          expect(entry.isCompleted, isFalse);
          await t.tapAt(t.getCenter(outside));
          await t.pumpAndSettle();
          expect(taps, consume ? 0 : 1);
          expect(entry.isCompleted, dismiss);
          if (!dismiss) key.currentState!.closeWithResult('ok');
          await t.pumpAndSettle();
          expect(await entry.future, dismiss ? null : 'ok');
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
