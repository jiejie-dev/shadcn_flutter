import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final mode in [
    'internal',
    'async',
    'asyncRange',
    'secondBoundary',
    'externalOnly',
    'roundTripOnly',
    'callbackRoundTrip',
    'reentrant',
    'controller',
    'range',
    'external',
    'roundTrip',
    'boundary',
    'decrease',
  ]) {
    testWidgets('step uses correction from submit callback $mode', (t) async {
      final ranged = mode == 'range' || mode == 'asyncRange';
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
      late VoidCallback again;
      void done(SliderValue v) {
        end.add(v);
        submitting = true;
        x.currentContext!.submitForm();
        submitting = false;
        if (mode == 'reentrant' && end.length == 1) again();
        if (mode == 'callbackRoundTrip') {
          c.setValue(.6);
          c.setValue(.3);
        }
      }

      final fixed = ranged
          ? const SliderValue.ranged(.5, .9)
          : SliderValue.single(
              mode == 'boundary' || mode == 'secondBoundary' ? 1 : .9,
            );
      await t.pumpWidget(
        ShadcnApp(
          home: Form(
            controller: form,
            onSubmit: (_, v) => saved.add(v[key] as SliderValue),
            child: FormEntry<SliderValue>(
              key: key,
              validator: ValidatorBuilder<SliderValue>((v) {
                if (submitting && v?.start == .3) {
                  final r = ReplaceResult<SliderValue>(
                    fixed,
                    state: FormValidationMode.submitted,
                  );
                  return mode.startsWith('async') ? Future.value(r) : r;
                }
                if (mode == 'secondBoundary' &&
                    submitting &&
                    v?.start == 1 &&
                    end.length == 2) {
                  return const ReplaceResult<SliderValue>(
                    SliderValue.single(.5),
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
      again = p.onIncrease!;
      again();
      await t.idle();
      expect(saved.first, fixed);
      if (mode.endsWith('Only') || mode == 'callbackRoundTrip') {
        if (mode.endsWith('Only')) c.setValue(.6);
        if (mode == 'roundTripOnly') c.setValue(.3);
        await t.pumpAndSettle();
        expect(end, hasLength(1));
        expect(c.value, SliderValue.single(mode == 'externalOnly' ? .6 : .3));
        expect(form.getValue(key), c.value);
        return;
      }
      if (mode == 'secondBoundary') {
        again();
        expect(form.getValue(key), const SliderValue.single(.5));
        p.onDecrease!();
        await t.pumpAndSettle();
        expect(saved.map((v) => v.start), [1, .5, .4]);
        expect(form.getValue(key), const SliderValue.single(.4));
        return;
      }
      if (mode == 'external' || mode == 'roundTrip') c.setValue(.6);
      if (mode == 'roundTrip') c.setValue(.3);
      if (mode == 'decrease') {
        p.onDecrease!();
      } else if (mode != 'reentrant') {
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
