import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const key = FormKey<SliderValue>('value');
  for (final value in [
    const SliderValue.single(15),
    const SliderValue.ranged(15, 25),
  ]) {
    testWidgets(
      'form uses real units for ${value.isRanged ? "range" : "single"}',
      (t) async {
        final c = FormController();
        SliderValue? validated;
        Widget page(SliderValue v) => ShadcnApp(
          home: Form(
            controller: c,
            child: FormEntry<SliderValue>(
              key: key,
              validator: ValidatorBuilder<SliderValue>((v) {
                validated = v;
                return null;
              }),
              child: Slider(
                min: 10,
                max: 30,
                divisions: 4,
                value: v,
                onChanged: (_) {},
              ),
            ),
          ),
        );
        await t.pumpWidget(page(value));
        expect(c.getValue(key), value);
        expect(validated, value);
        final result = await t.element(find.byType(Slider)).submitForm();
        expect(result.values[key], value);
        final next = value.isRanged
            ? const SliderValue.ranged(20, 30)
            : const SliderValue.single(20);
        await t.pumpWidget(page(next));
        expect(c.getValue(key), next);
      },
    );
  }
  late List<double> starts, values, ends;
  setUp(() {
    starts = [];
    values = [];
    ends = [];
  });
  Widget slider(double value) => Slider(
    value: SliderValue.single(value),
    divisions: 10,
    onChanged: (v) => values.add(v.value),
    onChangeStart: (v) => starts.add(v.value),
    onChangeEnd: (v) => ends.add(v.value),
  );
  testWidgets('scroll from slider after tap timeout never commits', (t) async {
    final scroll = ScrollController();
    await t.pumpWidget(
      ShadcnApp(
        home: SingleChildScrollView(
          controller: scroll,
          child: Column(
            children: [
              const SizedBox(height: 200),
              slider(.1),
              const SizedBox(height: 1200),
            ],
          ),
        ),
      ),
    );
    final g = await t.startGesture(t.getCenter(find.byType(Slider)));
    await t.pump(const Duration(milliseconds: 150));
    await g.moveBy(const Offset(0, -40));
    await g.moveBy(const Offset(0, -80));
    await g.up();
    await t.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect([...starts, ...values, ...ends], isEmpty);
  });
  testWidgets('cancel before tap is confirmed does not save', (t) async {
    await t.pumpWidget(ShadcnApp(home: Center(child: slider(.1))));
    final g = await t.startGesture(t.getCenter(find.byType(Slider)));
    await t.pump(const Duration(milliseconds: 200));
    await g.cancel();
    await t.pumpAndSettle();
    expect([...starts, ...values, ...ends], isEmpty);
  });
  testWidgets('tap at current position pairs lifecycle without a change', (
    t,
  ) async {
    await t.pumpWidget(ShadcnApp(home: Center(child: slider(.5))));
    await t.tap(find.byType(Slider));
    await t.pumpAndSettle();
    expect(starts, [.5]);
    expect(ends, [.5]);
    expect(values, isEmpty);
  });
  testWidgets('roundtrip drag ends exactly once at its origin', (t) async {
    await t.pumpWidget(ShadcnApp(home: Center(child: slider(.5))));
    final g = await t.startGesture(t.getCenter(find.byType(Slider)));
    await t.pump(const Duration(milliseconds: 200));
    await g.moveBy(const Offset(24, 0));
    await g.moveBy(const Offset(160, 0));
    await g.moveBy(const Offset(-160, 0));
    await g.up();
    await t.pumpAndSettle();
    expect(starts, [.5]);
    expect(values, [.7, .5]);
    expect(ends, [.5]);
  });
  testWidgets('read-only and disabled controlled sliders expose no actions', (
    t,
  ) async {
    final controller = SliderController(const SliderValue.single(.2));
    for (final child in [
      const Slider(value: SliderValue.single(.2)),
      ControlledSlider(controller: controller, enabled: false),
    ]) {
      await t.pumpWidget(ShadcnApp(home: Center(child: child)));
      final p = t
          .widgetList<Semantics>(find.byType(Semantics))
          .firstWhere((s) => s.properties.slider == true)
          .properties;
      expect(p.enabled, isFalse);
      expect(p.onIncrease, isNull);
      expect(p.onDecrease, isNull);
      await t.tap(find.byType(Slider));
      await t.pumpAndSettle();
      expect(controller.value.value, .2);
    }
  });
  testWidgets('end-only slider remains interactive', (t) async {
    await t.pumpWidget(
      ShadcnApp(
        home: Center(
          child: Slider(
            value: const SliderValue.single(.2),
            onChangeEnd: (v) => ends.add(v.value),
          ),
        ),
      ),
    );
    await t.tap(find.byType(Slider));
    await t.pumpAndSettle();
    expect(ends, [.5]);
  });

  testWidgets('system cancellation after drag start never commits a save', (
    t,
  ) async {
    await t.pumpWidget(ShadcnApp(home: Center(child: slider(.5))));
    final g = await t.startGesture(t.getCenter(find.byType(Slider)));
    await g.moveBy(const Offset(24, 0));
    await g.moveBy(const Offset(160, 0));
    await g.cancel();
    await t.pumpAndSettle();
    expect(starts, [.5]);
    expect(values, [.7]);
    expect(ends, isEmpty);
  });
  testWidgets(
    'controlled updates keep form in domain units including a grid change',
    (t) async {
      final c = FormController();
      final control = SliderController(const SliderValue.single(-5));
      Widget page(int divisions) => ShadcnApp(
        home: Form(
          controller: c,
          child: FormEntry<SliderValue>(
            key: key,
            child: ControlledSlider(
              controller: control,
              min: -10,
              max: 10,
              divisions: divisions,
            ),
          ),
        ),
      );
      await t.pumpWidget(page(4));
      expect(c.getValue(key)!.value, -5);
      control.value = const SliderValue.single(6);
      await t.pumpAndSettle();
      expect(c.getValue(key)!.value, 5);
      await t.pumpWidget(page(10));
      expect(c.getValue(key)!.value, 6);
      await t.tap(find.byType(Slider));
      await t.pumpAndSettle();
      expect(c.getValue(key)!.value, 0);
      expect(control.value.value, 0);
      await t.pumpWidget(const SizedBox());
      c.dispose();
      control.dispose();
    },
  );
}
