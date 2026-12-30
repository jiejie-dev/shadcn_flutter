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
    ValueChanged<SliderValue>? cancel,
    bool restore = true,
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
              restoreOnCancel: restore,
              onChangeCancel: cancel,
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
    for (final wrapped in [false, true]) {
      for (final proposal in [.2, .23]) {
        testWidgets(
          'reuse pending slider correction $proposal wrapped=$wrapped internal=$internal',
          (t) async {
            final first = Completer<ValidationResult?>();
            FutureOr<ValidationResult?>? previous;
            var submitting = false;
            await t.pumpWidget(
              page(
                internal: internal,
                validator: ValidatorBuilder<SliderValue>((value) {
                  if (!submitting) return first.future;
                  return wrapped
                      ? Future<ValidationResult?>.value(previous).then((v) => v)
                      : previous;
                }),
              ),
            );
            await t.pumpAndSettle();
            previous = form.getError(key);
            expect(previous, isA<Future<ValidationResult?>>());
            submitting = true;
            final pending = t.element(slider).submitForm();
            first.complete(
              ReplaceResult<SliderValue>(
                SliderValue.single(proposal),
                state: FormValidationMode.initial,
              ),
            );
            await t.pumpAndSettle();
            final result = await pending;
            expect(result.cancelled, isFalse);
            final valid = proposal == initial.value;
            expect(result.errors.keys, valid ? isEmpty : [key]);
            expect(saved, [if (valid) initial]);
            expect(form.getValue(key), initial);
            expect(changes, isEmpty);
          },
        );
      }
    }
    for (final async in [true, false]) {
      for (final lower in [.23, .53, .93]) {
        testWidgets(
          'reject unreachable lower bound $lower async=$async internal=$internal',
          (t) async {
            var active = false;
            await t.pumpWidget(
              page(
                internal: internal,
                validator: ValidatorBuilder<SliderValue>((v) {
                  if (!active || v == null || v.value >= lower) return null;
                  final r = ReplaceResult<SliderValue>(
                    SliderValue.single(lower),
                    state: FormValidationMode.submitted,
                  );
                  return async ? Future.value(r) : r;
                }),
              ),
            );
            await t.pumpAndSettle();
            active = true;
            t.element(slider).submitForm();
            await t.pumpAndSettle();
            expect(saved, isEmpty);
            expect(await form.getError(key), isA<InvalidResult>());
            expect(form.getValue(key), initial);
            expect(changes, isEmpty);
          },
        );
      }
    }
    for (final frame in [true, false]) {
      for (final restore in [true, false]) {
        testWidgets(
          'submit inside cancel restore=$restore frame=$frame internal=$internal',
          (t) async {
            final cancelled = <SliderValue>[];
            await t.pumpWidget(
              page(
                internal: internal,
                restore: restore,
                cancel: (v) {
                  cancelled.add(v);
                  t.element(slider).submitForm();
                },
              ),
            );
            await t.pumpAndSettle();
            final d = await t.startGesture(t.getCenter(slider));
            await d.moveBy(const Offset(30, 0));
            await d.moveBy(Offset(t.getSize(slider).width / 10, 0));
            final preview = changes.last;
            expect(preview, isNot(initial));
            if (frame) await t.pump();
            await d.cancel();
            final expected = restore ? initial : preview;
            expect(form.getValue(key), expected);
            await t.pumpAndSettle();
            expect(saved, [expected]);
            expect(cancelled, [initial]);
            expect(ends, isEmpty);
            expect(t.widget<Slider>(slider).value, expected);
          },
        );
      }
    }
    for (final input in ['keyboard', 'semantics', 'tap']) {
      testWidgets('correction during $input start internal=$internal', (
        t,
      ) async {
        var active = false;
        const corrected = SliderValue.single(.7);
        await t.pumpWidget(
          page(
            internal: internal,
            submit: false,
            start: () {
              active = true;
              t.element(slider).submitForm();
              active = false;
            },
            validator: ValidatorBuilder<SliderValue>(
              (v) => active && v == initial
                  ? const ReplaceResult<SliderValue>(
                      corrected,
                      state: FormValidationMode.submitted,
                    )
                  : null,
            ),
          ),
        );
        await t.pumpAndSettle();
        if (input == 'keyboard') {
          await t.sendKeyEvent(LogicalKeyboardKey.tab);
          await t.pump();
          await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        } else if (input == 'tap') {
          await t.tap(slider);
        } else {
          props(t).onIncrease!();
        }
        await t.pumpAndSettle();
        final result = input == 'tap'
            ? corrected
            : const SliderValue.single(.8);
        expect(saved, [corrected]);
        expect(changes, [result]);
        expect(ends, [result]);
        expect(form.getValue(key), result);
        expect(t.widget<Slider>(slider).value, result);
      });
    }
    for (final action in [
      'start',
      'startMove',
      'startFrame',
      'step',
      'tap',
      'snap',
      'asyncSnap',
      'cancelSnap',
    ]) {
      testWidgets(
        'one terminal event and one grid value $action internal=$internal',
        (t) async {
          var correcting = false;
          final offGrid = action.toLowerCase().contains('snap');
          final target = SliderValue.single(
            action == 'step'
                ? 1
                : offGrid
                ? .73
                : .7,
          );
          final expected = SliderValue.single(action == 'step' ? 1 : .7);
          void submit() {
            correcting = true;
            t.element(slider).submitForm();
            correcting = false;
          }

          await t.pumpWidget(
            page(
              internal: internal,
              start: action.startsWith('start') ? submit : null,
              validator: ValidatorBuilder<SliderValue>((v) {
                if (!correcting || v != initial) return null;
                final r = ReplaceResult<SliderValue>(
                  target,
                  state: FormValidationMode.submitted,
                );
                return action == 'asyncSnap' ? Future.value(r) : r;
              }),
            ),
          );
          await t.pumpAndSettle();
          if (!action.startsWith('start')) submit();
          if (action == 'asyncSnap') await t.idle();
          if (action == 'tap') {
            await t.tapAt(
              t.getTopLeft(slider) + Offset(t.getSize(slider).width * .70, 8),
            );
          } else if (action == 'step') {
            props(t).onIncrease!();
          } else {
            final d = await t.startGesture(t.getCenter(slider));
            await d.moveBy(const Offset(30, 0));
            if (action == 'startFrame') {
              await t.pump();
              expect(ends, isEmpty);
            }
            if (action == 'startMove') {
              await d.moveBy(Offset(t.getSize(slider).width / 10, 0));
            }
            if (action == 'cancelSnap') {
              await d.cancel();
            } else {
              await d.up();
            }
          }
          final result = action == 'startMove'
              ? const SliderValue.single(.8)
              : expected;
          await t.pumpAndSettle();
          expect(saved, [expected, if (action != 'cancelSnap') result]);
          expect(ends, [if (action != 'cancelSnap') result]);
          expect(changes, [expected, if (result != expected) result]);
          expect(form.getValue(key), result);
          expect(t.widget<Slider>(slider).value, result);
          if (!internal) expect(model.value, result);
        },
      );
    }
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
  for (final previewFrame in [false, true]) {
    for (final ranged in [false, true]) {
      testWidgets('external edit during drag is submitted before rebuild '
          'preview=$previewFrame range=$ranged', (t) async {
        if (ranged) model.setRange(.2, .8);
        await t.pumpWidget(page());
        final drag = await t.startGesture(t.getCenter(slider));
        await drag.moveBy(const Offset(30, 0));
        await drag.moveBy(const Offset(100, 0));
        expect(changes, isNotEmpty);
        if (previewFrame) await t.pump();
        final edit = ranged
            ? const SliderValue.ranged(.4, .9)
            : const SliderValue.single(.9);
        model.value = edit;
        await drag.up();
        t.element(slider).submitForm();
        expect(saved, [edit]);
        expect(ends, isEmpty);
        await t.pumpAndSettle();
        expect(model.value, edit);
        expect(form.getValue(key), edit);
        expect(t.widget<Slider>(slider).value, edit);
      });
    }
  }
  for (final internal in [false, true]) {
    for (final action in [
      'short',
      'stationary',
      'frame',
      'cancel',
      'external',
    ]) {
      if (internal && action == 'external') continue;
      testWidgets('pending correction and drag $action internal=$internal', (
        t,
      ) async {
        var correcting = false;
        const fixed = SliderValue.single(.7);
        await t.pumpWidget(
          page(
            internal: internal,
            validator: ValidatorBuilder<SliderValue>(
              (v) => correcting && v == initial
                  ? const ReplaceResult<SliderValue>(
                      fixed,
                      state: FormValidationMode.submitted,
                    )
                  : null,
            ),
          ),
        );
        await t.pumpAndSettle();
        correcting = true;
        t.element(slider).submitForm();
        correcting = false;
        expect(saved, [fixed]);
        final drag = await t.startGesture(t.getCenter(slider));
        await drag.moveBy(const Offset(30, 0));
        if (action == 'short') await drag.moveBy(const Offset(2, 0));
        if (action == 'external') model.setValue(.4);
        if (action == 'frame' || action == 'cancel') {
          await t.pump();
          expect(ends, isEmpty);
          expect(saved, [fixed]);
          await drag.moveBy(Offset(t.getSize(slider).width / 10, 0));
        }
        if (action == 'cancel') {
          await drag.cancel();
        } else {
          await drag.up();
        }
        await t.pumpAndSettle();
        final expected = switch (action) {
          'frame' => const SliderValue.single(.8),
          'external' => const SliderValue.single(.4),
          _ => fixed,
        };
        final finished = action != 'cancel' && action != 'external';
        expect(ends, [if (finished) expected]);
        expect(saved, [fixed, if (finished) expected]);
        expect(t.widget<Slider>(slider).value, expected);
        expect(form.getValue(key), expected);
        if (!internal) expect(model.value, expected);
      });
    }
    testWidgets('drag starts at pending submit correction internal=$internal', (
      t,
    ) async {
      var correcting = false;
      const target = SliderValue.single(.7);
      await t.pumpWidget(
        page(
          internal: internal,
          validator: ValidatorBuilder<SliderValue>((v) {
            if (!correcting || v != initial) return null;
            return const ReplaceResult<SliderValue>(
              target,
              state: FormValidationMode.submitted,
            );
          }),
        ),
      );
      await t.pumpAndSettle();
      correcting = true;
      t.element(slider).submitForm();
      correcting = false;
      expect(saved, [target]);
      final drag = await t.startGesture(t.getCenter(slider));
      await drag.moveBy(const Offset(30, 0));
      await drag.moveBy(Offset(t.getSize(slider).width / 10, 0));
      await drag.up();
      const expected = SliderValue.single(.8);
      expect(ends, [expected]);
      expect(saved, [target, expected]);
      await t.pumpAndSettle();
      expect(t.widget<Slider>(slider).value, expected);
      expect(form.getValue(key), expected);
    });
  }
  for (final async in [false, true]) {
    for (final valid in [false, true]) {
      testWidgets(
        'revalidate clamped range before submit async=$async valid=$valid',
        (t) async {
          const original = SliderValue.ranged(.2, .7);
          const raw = SliderValue.ranged(1.4, .32);
          const snapped = SliderValue.ranged(.3, 1);
          model.value = original;
          final checked = <SliderValue?>[];
          var submitting = false;
          await t.pumpWidget(
            page(
              submit: false,
              validator: ValidatorBuilder<SliderValue>((v) {
                if (!submitting) return null;
                checked.add(v);
                if (v == original) {
                  const replacement = ReplaceResult<SliderValue>(
                    raw,
                    state: FormValidationMode.submitted,
                  );
                  return async ? Future.value(replacement) : replacement;
                }
                if (!valid && v == snapped) {
                  return const InvalidResult(
                    'range',
                    state: FormValidationMode.submitted,
                  );
                }
                return null;
              }),
            ),
          );
          await t.pumpAndSettle();
          submitting = true;
          t.element(slider).submitForm();
          await t.pumpAndSettle();
          expect(checked, containsAllInOrder([original, snapped]));
          expect(checked, isNot(contains(raw)));
          expect(saved, [if (valid) snapped]);
          expect(model.value, valid ? snapped : original);
          expect(form.getValue(key), model.value);
          expect(changes, [if (valid) snapped]);
          expect(ends, changes);
        },
      );
    }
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
