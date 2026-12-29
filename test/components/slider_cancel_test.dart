import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final origin in [
    const SliderValue.single(15),
    const SliderValue.ranged(15, 25),
  ]) {
    for (final restore in [true, false]) {
      for (final pump in [true, false]) {
        testWidgets(
          'cancel range=${origin.isRanged} restore=$restore rebuild=$pump',
          (t) async {
            final controller = SliderController(origin);
            addTearDown(controller.dispose);
            final cancelled = <SliderValue>[];
            final ended = <SliderValue>[];
            await t.pumpWidget(
              ShadcnApp(
                home: Center(
                  child: ControlledSlider(
                    controller: controller,
                    min: 10,
                    max: 30,
                    restoreOnCancel: restore,
                    onChangeCancel: cancelled.add,
                    onChangeEnd: ended.add,
                  ),
                ),
              ),
            );
            final drag = await t.startGesture(t.getCenter(find.byType(Slider)));
            await drag.moveBy(const Offset(28, 0));
            await drag.moveBy(const Offset(80, 0));
            if (pump) await t.pump();
            final preview = controller.value;
            expect(preview, isNot(origin));
            await drag.cancel();
            await t.pumpAndSettle();
            expect(cancelled, [origin]);
            expect(ended, isEmpty);
            expect(controller.value, restore ? origin : preview);
            expect(
              t.widget<Slider>(find.byType(Slider)).value,
              controller.value,
            );
            await t.tap(find.byType(Slider));
            await t.pumpAndSettle();
            expect(cancelled, hasLength(1));
            expect(ended, hasLength(1));
          },
        );
      }
    }
  }
}
