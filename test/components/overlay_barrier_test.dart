import 'dart:ui' as ui;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final h in [
    const PopoverOverlayHandler(),
    const FixedTooltipOverlayHandler(),
  ]) {
    for (final modal in [true, false]) {
      testWidgets('${h.runtimeType} barrier modal=$modal', (t) async {
        final key = GlobalKey();
        await t.pumpWidget(
          RepaintBoundary(
            key: key,
            child: const ShadcnApp(
              home: ColoredBox(
                color: Color(0xffffffff),
                child: Center(child: Text('anchor')),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        Future<void> pixel(int expected) async {
          final render =
              key.currentContext!.findRenderObject() as RenderRepaintBoundary;
          final color = await t.runAsync(() async {
            final image = await render.toImage();
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            final col = bytes!.getUint32((10 * image.width + 10) * 4);
            image.dispose();
            return col;
          });
          expect(color, expected);
        }

        await pixel(0xffffffff);
        final entry = h.show(
          context: t.element(find.text('anchor')),
          modal: modal,
          consumeOutsideTaps: true,
          alignment: Alignment.center,
          overlayBarrier: const OverlayBarrier(
            padding: EdgeInsets.all(2),
            borderRadius: BorderRadius.all(Radius.circular(4)),
            barrierColor: Color(0xffff0000),
          ),
          builder: (_) => const Text('panel'),
        );
        await t.pumpAndSettle();
        expect(find.text('panel'), findsOneWidget);
        await pixel(modal ? 0xff0000ff : 0xffffffff);
        if (modal) {
          final backdrop = t.widget<ModalBackdrop>(find.byType(ModalBackdrop));
          expect(backdrop.padding, const EdgeInsets.all(2));
          expect(backdrop.borderRadius, BorderRadius.circular(4));
        }
        entry.remove();
        await t.pumpAndSettle();
        await pixel(0xffffffff);
      });
    }
  }
}
