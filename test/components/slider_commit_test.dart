import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final mode in [
    'raw',
    'delayed',
    'accepted',
    'correct',
    'normalized',
    'boundary',
    'internal',
    'external',
    'range',
  ]) {
    testWidgets('slider commit $mode', (t) async {
      final c = SliderController(
        mode == 'range'
            ? const SliderValue.ranged(.2, .8)
            : const SliderValue.single(.2),
      );
      final form = FormController();
      addTearDown(c.dispose);
      addTearDown(form.dispose);
      const key = FormKey<SliderValue>('s');
      final end = <SliderValue>[], saved = <SliderValue>[];
      final x = GlobalKey();
      void done(SliderValue v) {
        end.add(v);
        x.currentContext!.submitForm();
      }

      await t.pumpWidget(
        ShadcnApp(
          home: Form(
            controller: form,
            onSubmit: (_, v) => saved.add(v[key] as SliderValue),
            child: FormEntry<SliderValue>(
              key: key,
              validator: ValidatorBuilder<SliderValue>((v) {
                if (mode == 'boundary' && v?.end == .3) {
                  return const ReplaceResult<SliderValue>(
                    SliderValue.single(1),
                    state: FormValidationMode.changed,
                  );
                }
                if (mode == 'range' && v?.start == .3) {
                  return const ReplaceResult<SliderValue>(
                    SliderValue.ranged(.5, .9),
                    state: FormValidationMode.changed,
                  );
                }
                if (['normalized', 'internal', 'external'].contains(mode) &&
                    v?.end == .3) {
                  return const ReplaceResult<SliderValue>(
                    SliderValue.single(.9),
                    state: FormValidationMode.changed,
                  );
                }
                return null;
              }),
              child: Center(
                key: x,
                child: ['raw', 'delayed', 'accepted'].contains(mode)
                    ? ValueListenableBuilder<SliderValue>(
                        valueListenable: c,
                        builder: (_, v, _) => Slider(
                          value: v,
                          divisions: 10,
                          onChanged: (next) {
                            if (mode == 'accepted') c.value = next;
                          },
                          onChangeEnd: done,
                        ),
                      )
                    : ControlledSlider(
                        controller: mode == 'internal' ? null : c,
                        initialValue: c.value,
                        divisions: 10,
                        onChangeStart: (_) {
                          if (mode == 'correct') c.setValue(.74);
                        },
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
      if (mode == 'external') c.setValue(.5);
      if ([
        'normalized',
        'internal',
        'external',
        'boundary',
        'range',
      ].contains(mode)) {
        p.onIncrease!();
      }
      if (mode == 'delayed') c.setValue(.6);
      await t.pumpAndSettle();
      if (['raw', 'delayed', 'accepted'].contains(mode)) {
        expect(saved.single.value, .2);
        expect(end.single.value, .3);
        expect(form.getValue(key), c.value);
      } else if (mode == 'correct') {
        expect(c.value.value, .74);
        expect(end.single.value, .7);
        expect(saved.single.value, .7);
      } else {
        expect(saved, end);
        if (mode == 'boundary') {
          expect(saved.map((v) => v.value), [1.0, 1.0]);
        } else if (mode == 'range') {
          expect(saved.last, const SliderValue.ranged(.6, .9));
        } else {
          expect(saved.map((v) => v.value), [
            .9,
            mode == 'external' ? .6 : 1.0,
          ]);
        }
        expect(form.getValue(key), saved.last);
        expect(t.widget<Slider>(find.byType(Slider)).value, saved.last);
      }
    });
  }
}
