import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final action in [
    'tap',
    'drag',
    'step',
    'twice',
    'cancel',
    'cancelReedit',
    'tapReplace',
    'dragReplace',
    'stepReplace',
    'write',
    'writeCancel',
    'offgrid',
  ]) {
    for (final internal in [true, false]) {
      testWidgets('controlled form onChanged $action internal=$internal', (
        t,
      ) async {
        const key = FormKey<SliderValue>('volume');
        const initial = SliderValue.single(.2);
        final controller = SliderController(initial);
        final form = FormController();
        addTearDown(form.dispose);
        addTearDown(controller.dispose);
        final saved = <double>[],
            changes = <double>[],
            fromForm = <double?>[],
            ends = <double>[],
            cancels = <double>[];
        final findSlider = find.byType(Slider);
        var active = false;
        double? live() => form.getValue(key)?.value;
        void submit() {
          active = true;
          t.element(findSlider).submitForm();
        }

        await t.pumpWidget(
          ShadcnApp(
            home: Form(
              controller: form,
              onSubmit: (_, v) => saved.add((v[key] as SliderValue).value),
              child: FormEntry<SliderValue>(
                key: key,
                validator: ValidatorBuilder<SliderValue>(
                  (v) => action.endsWith('Replace') && active && v!.value < .8
                      ? const ReplaceResult<SliderValue>(
                          SliderValue.single(.8),
                          state: FormValidationMode.submitted,
                        )
                      : null,
                ),
                child: Center(
                  child: ControlledSlider(
                    controller: internal ? null : controller,
                    initialValue: initial,
                    divisions: 10,
                    onChanged: (v) {
                      changes.add(v.value);
                      fromForm.add(live());
                      if (changes.length == 1 && !action.contains('ancel')) {
                        if (action == 'write') {
                          controller.value = const SliderValue.single(.9);
                        }
                        submit();
                      }
                    },
                    onChangeStart: (v) {
                      if (action == 'offgrid') {
                        controller.value = const SliderValue.single(.34);
                      }
                    },
                    onChangeCancel: (v) {
                      cancels.add(v.value);
                      if (action == 'writeCancel') {
                        controller.value = const SliderValue.single(.9);
                      }
                      submit();
                    },
                    onChangeEnd: (v) {
                      ends.add(v.value);
                      if (action == 'offgrid' && !internal) submit();
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        void step() => t
            .widgetList<Semantics>(find.byType(Semantics))
            .firstWhere((s) => s.properties.slider == true)
            .properties
            .onIncrease!();
        if (action.startsWith('drag') || action.contains('ancel')) {
          final g = await t.startGesture(t.getCenter(findSlider));
          await g.moveBy(const Offset(25, 0));
          await g.moveBy(const Offset(90, 0));
          if (action.contains('ancel')) {
            await g.cancel();
            if (action == 'cancelReedit') step();
          } else {
            await g.up();
          }
        } else if (action.startsWith('tap')) {
          await t.tap(findSlider);
        } else {
          step();
          if (action == 'twice') step();
        }
        final sync = live();
        await t.pumpAndSettle();
        final cancel = action.contains('ancel');
        final first = action.startsWith('tap') ? .5 : .3;
        final write = action.startsWith('write') && !internal;
        final expected = write
            ? .9
            : cancel
            ? .2
            : action.endsWith('Replace')
            ? .8
            : first;
        expect(fromForm, changes);
        expect(saved, [expected]);
        expect(
          ends,
          action == 'cancelReedit'
              ? [.3]
              : cancel
              ? isEmpty
              : action == 'twice'
              ? [.3, .4]
              : [expected],
        );
        expect(cancels, cancel ? [.2] : isEmpty);
        final last = action == 'twice'
            ? .4
            : action == 'cancelReedit'
            ? .3
            : expected;
        expect(sync, last);
        expect(live(), last);
        expect(t.takeException(), isNull);
      });
    }
  }
}
