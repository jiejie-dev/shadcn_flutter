import 'dart:async';
import 'package:flutter/semantics.dart' show SemanticsProperties;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const key = FormKey<SliderValue>('volume');
  const initial = SliderValue.single(.2);
  final slider = find.byType(Slider);
  late SliderController model;
  late FormController form;
  late List<SliderValue> ends, saved, changes;
  setUp(() {
    form = FormController();
    model = SliderController(initial);
    addTearDown(form.dispose);
    addTearDown(model.dispose);
    ends = [];
    saved = [];
    changes = [];
  });
  Widget page({
    bool internal = false,
    bool submit = true,
    VoidCallback? start,
    Validator<SliderValue>? validator,
  }) => ShadcnApp(
    home: Form(
      controller: form,
      onSubmit: (_, values) => saved.add(values[key] as SliderValue),
      child: FormEntry<SliderValue>(
        key: key,
        validator: validator,
        child: Builder(
          builder: (context) => Center(
            child: ControlledSlider(
              controller: internal ? null : model,
              initialValue: initial,
              divisions: 10,
              onChangeStart: (_) => start?.call(),
              onChanged: changes.add,
              onChangeEnd: (value) {
                ends.add(value);
                if (submit) context.submitForm();
              },
            ),
          ),
        ),
      ),
    ),
  );
  SemanticsProperties props(WidgetTester t) => t
      .widgetList<Semantics>(find.byType(Semantics))
      .firstWhere((s) => s.properties.slider == true)
      .properties;
  for (final internal in [true, false]) {
    for (final action in ['tap', 'drag', 'keyboard', 'semantics']) {
      testWidgets('submit synchronously on $action internal=$internal', (
        t,
      ) async {
        await t.pumpWidget(page(internal: internal));
        switch (action) {
          case 'tap':
            await t.tap(slider);
          case 'drag':
            final drag = await t.startGesture(t.getCenter(slider));
            await drag.moveBy(const Offset(30, 0));
            await drag.moveBy(const Offset(100, 0));
            await drag.up();
          case 'keyboard':
            await t.sendKeyEvent(LogicalKeyboardKey.tab);
            await t.pump();
            await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          case 'semantics':
            props(t).onIncrease!();
        }
        expect(ends, hasLength(1));
        expect(ends.single, isNot(initial));
        expect(saved, ends);
        expect(form.getValue(key), ends.single);
        await t.pumpAndSettle();
        expect(t.widget<Slider>(slider).value, saved.single);
      });
    }
    testWidgets('repeated steps accumulate before a frame internal=$internal', (
      t,
    ) async {
      await t.pumpWidget(page(internal: internal));
      final thumb = props(t);
      thumb.onIncrease!();
      thumb.onIncrease!();
      thumb.onDecrease!();
      thumb.onDecrease!();
      expect(ends.map((v) => v.value), [.3, .4, .3, .2]);
      expect(saved, ends);
      expect(changes, ends);
      await t.pumpAndSettle();
      expect(form.getValue(key), initial);
    });
  }
  testWidgets('range steps use the updated peer and new position', (t) async {
    model.setRange(.2, .7);
    await t.pumpWidget(page());
    final lower = props(t);
    model.setRange(.4, .9);
    lower.onIncrease!();
    expect(model.value, const SliderValue.ranged(.5, .9));
    expect(saved, [model.value]);
    await t.pumpAndSettle();
  });
  testWidgets('external update between rendering and key press wins', (
    t,
  ) async {
    await t.pumpWidget(page());
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    model.setValue(.8);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(model.value, const SliderValue.single(.9));
    expect(saved, [model.value]);
    await t.pumpAndSettle();
  });
  testWidgets('round trip in onChangeStart supersedes the proposal', (t) async {
    await t.pumpWidget(
      page(
        start: () {
          model.setValue(.9);
          model.value = initial;
        },
      ),
    );
    await t.tap(slider);
    expect(ends, [initial]);
    expect(saved, ends);
    expect(changes, isEmpty);
    await t.pumpAndSettle();
  });
  for (final async in [false, true]) {
    testWidgets('submit observes corrected value async=$async', (t) async {
      const corrected = SliderValue.single(.9);
      const replace = ReplaceResult<SliderValue>(
        corrected,
        state: FormValidationMode.changed,
      );
      final gate = Completer<ValidationResult?>();
      await t.pumpWidget(
        page(
          validator: ValidatorBuilder<SliderValue>((v) {
            if (v == initial || v == corrected) return null;
            if (async) return gate.future;
            return replace;
          }),
        ),
      );
      await t.tap(slider);
      if (async) {
        expect(saved, isEmpty);
        gate.complete(replace);
      }
      await t.pumpAndSettle();
      expect(ends, hasLength(1));
      if (!async) expect(ends.single, corrected);
      expect(saved, [corrected]);
      expect(form.getValue(key), corrected);
      expect(model.value, corrected);
    });
  }
}
