import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const origin = SliderValue.single(.3);
  const external = SliderValue.single(.8);
  late SliderController controller;
  late List<SliderValue> cancelled, ended;
  setUp(() {
    controller = SliderController(origin);
    addTearDown(controller.dispose);
    cancelled = [];
    ended = [];
  });
  Widget page({
    ValueChanged<SliderValue>? changed,
    bool enabled = true,
    bool restore = true,
    bool internal = false,
    int? divisions,
    double min = 0,
  }) => ShadcnApp(
    home: Center(
      child: ControlledSlider(
        initialValue: origin,
        controller: internal ? null : controller,
        enabled: enabled,
        min: min,
        divisions: divisions,
        restoreOnCancel: restore,
        onChanged: changed,
        onChangeCancel: cancelled.add,
        onChangeEnd: ended.add,
      ),
    ),
  );
  final slider = find.byType(Slider);
  Future<TestGesture> start(WidgetTester t) async {
    final drag = await t.startGesture(t.getCenter(slider));
    await drag.moveBy(const Offset(28, 0));
    await drag.moveBy(const Offset(80, 0));
    await t.pump();
    expect(t.widget<Slider>(slider).value, isNot(origin));
    return drag;
  }

  for (final internal in [true, false]) {
    for (final restore in [true, false]) {
      testWidgets('disable during drag internal=$internal restore=$restore', (
        t,
      ) async {
        await t.pumpWidget(page(internal: internal, restore: restore));
        final drag = await start(t);
        final preview = t.widget<Slider>(slider).value;
        await t.pumpWidget(
          page(enabled: false, internal: internal, restore: restore),
        );
        await drag.cancel();
        await t.pumpAndSettle();
        expect(t.widget<Slider>(slider).value, restore ? origin : preview);
        expect(cancelled, [origin]);
        expect(ended, isEmpty);
      });
    }
  }
  for (final pump in [true, false]) {
    testWidgets('external write survives cancel after rebuild=$pump', (
      t,
    ) async {
      await t.pumpWidget(page());
      final drag = await start(t);
      controller.value = external;
      if (pump) await t.pump();
      await drag.cancel();
      await t.pumpAndSettle();
      expect(controller.value, external);
      expect(cancelled, [external]);
      expect(ended, isEmpty);
    });
  }
  testWidgets('grid change interrupts a live drag once', (t) async {
    await t.pumpWidget(page());
    final drag = await start(t);
    await t.pumpWidget(page(divisions: 10));
    await drag.up();
    await t.pumpAndSettle();
    expect(controller.value, origin);
    expect(cancelled, [origin]);
    expect(ended, isEmpty);
  });
  for (final cancelOwner in [true, false]) {
    testWidgets(
      'only the primary pointer drives and ends a drag cancel=$cancelOwner',
      (t) async {
        await t.pumpWidget(page());
        final drag = await start(t);
        final preview = controller.value;
        final second = await t.startGesture(t.getCenter(slider));
        await second.moveBy(const Offset(-45, 0));
        await second.moveBy(const Offset(-120, 0));
        expect(controller.value, preview);
        if (cancelOwner) {
          await drag.cancel();
          await second.up();
        } else {
          await second.cancel();
          expect(cancelled, isEmpty);
          await drag.moveBy(const Offset(40, 0));
          await drag.up();
        }
        await t.pumpAndSettle();
        expect(cancelled, cancelOwner ? [origin] : isEmpty);
        expect(ended, cancelOwner ? isEmpty : hasLength(1));
        expect(
          controller.value.value,
          cancelOwner ? origin.value : greaterThan(preview.value),
        );
      },
    );
  }

  testWidgets('shrinking bounds clamps rollback to a valid value', (t) async {
    await t.pumpWidget(page());
    final drag = await start(t);
    await t.pumpWidget(page(min: .35));
    await drag.cancel();
    await t.pumpAndSettle();
    expect(controller.value.value, .35);
    expect(cancelled.single.value, .35);
    expect(ended, isEmpty);
  });

  for (final cancel in [false, true]) {
    for (final mode in ['switch', 'detach', 'internal', 'switchBack']) {
      testWidgets('discard previous drag on $mode cancel=$cancel', (t) async {
        await t.pumpWidget(page());
        final drag = await start(t);
        final old = controller;
        final preview = old.value;
        final next = SliderController(external);
        addTearDown(next.dispose);
        controller = next;
        await t.pumpWidget(
          mode == 'detach'
              ? const SizedBox()
              : page(internal: mode == 'internal'),
        );
        if (mode == 'switchBack') {
          controller = old;
          await t.pumpWidget(page());
        }
        await drag.moveBy(const Offset(60, 0));
        if (cancel) {
          await drag.cancel();
        } else {
          await drag.up();
        }
        await t.pumpAndSettle();
        expect(next.value, external);
        expect(old.value, preview);
        expect(cancelled, isEmpty);
        expect(ended, isEmpty);
        if (mode == 'switch') {
          final fresh = await start(t);
          await fresh.up();
          await t.pumpAndSettle();
          expect(ended, [next.value]);
          expect(next.value, isNot(external));
        }
      });
    }
    for (final range in [true, false]) {
      testWidgets('model wins before next frame range=$range cancel=$cancel', (
        t,
      ) async {
        if (range) controller.setRange(.1, .6);
        await t.pumpWidget(page());
        final drag = await start(t);
        final latest = range ? const SliderValue.ranged(.2, .9) : external;
        controller.value = origin;
        controller.value = latest;
        await drag.moveBy(const Offset(40, 0));
        if (cancel) {
          await drag.cancel();
        } else {
          await drag.up();
        }
        await t.pumpAndSettle();
        expect(controller.value, latest);
        expect(t.widget<Slider>(slider).value, latest);
        expect(cancelled, [latest]);
        expect(ended, isEmpty);
      });
    }
  }
  testWidgets('write from preview callback wins', (t) async {
    await t.pumpWidget(page(changed: (_) => controller.value = external));
    final drag = await start(t);
    await drag.up();
    await t.pumpAndSettle();
    expect(controller.value, external);
    expect(cancelled, [external]);
    expect(ended, isEmpty);
  });
  testWidgets('internal preview can roll back before rebuild', (t) async {
    final changes = <SliderValue>[];
    await t.pumpWidget(page(internal: true, changed: changes.add));
    final drag = await t.startGesture(t.getCenter(slider));
    await drag.moveBy(const Offset(28, 0));
    await drag.moveBy(const Offset(80, 0));
    await drag.cancel();
    await t.pumpAndSettle();
    expect(changes.first, isNot(origin));
    expect(changes.last, origin);
    expect(t.widget<Slider>(slider).value, origin);
    expect(cancelled, [origin]);
    expect(ended, isEmpty);
  });
}
