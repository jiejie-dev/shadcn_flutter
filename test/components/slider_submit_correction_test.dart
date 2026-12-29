import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final mode in [
    'internal',
    'controller',
    'range',
    'external',
    'roundTrip',
    'boundary',
    'decrease',
  ]) {
    testWidgets('step uses correction from submit callback $mode', (t) async {
      final ranged = mode == 'range';
      final c = SliderController(
        ranged
            ? const SliderValue.ranged(.2, .8)
            : const SliderValue.single(.2),
      );
      final form = FormController();
      addTearDown(c.dispose);
      addTearDown(form.dispose);
      const key = FormKey<SliderValue>('s');
      final end = <SliderValue>[], saved = <SliderValue>[];
      final x = GlobalKey();
      var submitting = false;
      void done(SliderValue v) {
        end.add(v);
        submitting = true;
        x.currentContext!.submitForm();
        submitting = false;
      }

      final fixed = ranged
          ? const SliderValue.ranged(.5, .9)
          : SliderValue.single(mode == 'boundary' ? 1 : .9);
      await t.pumpWidget(
        ShadcnApp(
          home: Form(
            controller: form,
            onSubmit: (_, v) => saved.add(v[key] as SliderValue),
            child: FormEntry<SliderValue>(
              key: key,
              validator: ValidatorBuilder<SliderValue>((v) {
                if (submitting && v?.start == .3) {
                  return ReplaceResult<SliderValue>(
                    fixed,
                    state: FormValidationMode.submitted,
                  );
                }
                return null;
              }),
              child: Center(
                key: x,
                child: ControlledSlider(
                  controller: mode == 'internal' ? null : c,
                  initialValue: c.value,
                  divisions: 10,
                  onChangeEnd: done,
                ),
              ),
            ),
          ),
        ),
      );
      final p = t
          .widgetList<Semantics>(find.byType(Semantics))
          .firstWhere((s) => s.properties.slider == true)
          .properties;
      p.onIncrease!();
      expect(saved.single, fixed);
      if (mode == 'external' || mode == 'roundTrip') c.setValue(.6);
      if (mode == 'roundTrip') c.setValue(.3);
      if (mode == 'decrease') {
        p.onDecrease!();
      } else {
        p.onIncrease!();
      }
      await t.pumpAndSettle();
      final target = ranged
          ? const SliderValue.ranged(.6, .9)
          : SliderValue.single(switch (mode) {
              'external' => .7,
              'roundTrip' => .4,
              'decrease' => .8,
              _ => 1,
            });
      expect(end, hasLength(2));
      expect(saved, [fixed, target]);
      expect(form.getValue(key), target);
      expect(t.widget<Slider>(find.byType(Slider)).value, target);
    });
  }
}
