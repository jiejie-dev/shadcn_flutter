import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const initial = SliderValue.single(.2), external = SliderValue.single(.9);
  const key = FormKey<SliderValue>('volume');
  late SliderController c;
  late List<SliderValue> end, cancel, change;
  final slider = find.byType(Slider);
  setUp(() {
    c = SliderController(initial);
    addTearDown(c.dispose);
    end = [];
    cancel = [];
    change = [];
  });
  Widget page({
    String? write,
    Validator<SliderValue>? rule,
    FormController? form,
    bool internal = false,
  }) => ShadcnApp(
    home: Form(
      controller: form,
      child: FormEntry<SliderValue>(
        key: key,
        validator: rule,
        child: Center(
          child: ControlledSlider(
            controller: internal ? null : c,
            initialValue: initial,
            onChangeStart: (_) {
              if (write == 'start') c.value = external;
            },
            onChanged: (v) {
              change.add(v);
              if (write == 'change') c.value = external;
            },
            onChangeEnd: end.add,
            onChangeCancel: cancel.add,
          ),
        ),
      ),
    ),
  );
  Future<void> move(TestGesture g) async {
    await g.moveBy(const Offset(30, 0));
    await g.moveBy(const Offset(80, 0));
  }

  for (final action in ['tap', 'up', 'cancel']) {
    for (final pump in [false, true]) {
      testWidgets(
        'model changes before recognition action=$action pump=$pump',
        (t) async {
          await t.pumpWidget(page());
          final g = await t.startGesture(t.getCenter(slider));
          c.value = external;
          if (pump) await t.pump();
          if (action != 'tap') await move(g);
          if (action == 'cancel') {
            await g.cancel();
          } else {
            await g.up();
          }
          await t.pumpAndSettle();
          expect(c.value, external);
          expect(end, isEmpty);
          expect(change, isEmpty);
          expect(cancel, action == 'tap' ? isEmpty : [external]);
          await t.tap(slider);
          await t.pumpAndSettle();
          expect(end, [c.value]);
        },
      );
    }
  }
  for (final write in ['start', 'change']) {
    for (final action in ['tap', 'keyboard', 'semantics']) {
      testWidgets('authoritative $write callback on $action', (t) async {
        await t.pumpWidget(page(write: write));
        switch (action) {
          case 'tap':
            await t.tap(slider);
          case 'keyboard':
            await t.sendKeyEvent(LogicalKeyboardKey.tab);
            await t.pump();
            await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          case 'semantics':
            t
                .widgetList<Semantics>(find.byType(Semantics))
                .firstWhere((s) => s.properties.slider == true)
                .properties
                .onIncrease!();
        }
        await t.pumpAndSettle();
        expect(c.value, external);
        expect(end, [external]);
        expect(cancel, isEmpty);
        expect(change, write == 'start' ? isEmpty : hasLength(1));
      });
    }
  }
  for (final internal in [true, false]) {
    for (final timing in ['sync', 'async', 'afterEnd']) {
      testWidgets(
        'form correction terminates once internal=$internal timing=$timing',
        (t) async {
          final form = FormController();
          addTearDown(form.dispose);
          final gate = Completer<ValidationResult?>();
          const replacement = ReplaceResult<SliderValue>(
            external,
            state: FormValidationMode.changed,
          );
          final rule = ValidatorBuilder<SliderValue>((v) {
            if (v == initial || v == external) return null;
            if (timing == 'sync') return replacement;
            return gate.future;
          });
          await t.pumpWidget(page(form: form, rule: rule, internal: internal));
          final g = await t.startGesture(t.getCenter(slider));
          await move(g);
          await t.pump();
          if (timing == 'afterEnd') await g.up();
          if (timing != 'sync') gate.complete(replacement);
          await t.pumpAndSettle();
          if (timing != 'afterEnd') {
            await g.moveBy(const Offset(-30, 0));
            await g.cancel();
          }
          await t.pumpAndSettle();
          expect(form.getValue(key), external);
          expect(t.widget<Slider>(slider).value, external);
          expect(end, hasLength(1));
          if (timing != 'afterEnd') expect(end.single, external);
          expect(cancel, isEmpty);
        },
      );
    }
  }

  testWidgets('model round trip before recognition invalidates the pointer', (
    t,
  ) async {
    await t.pumpWidget(page());
    final g = await t.startGesture(t.getCenter(slider));
    c.value = external;
    c.value = initial;
    await move(g);
    await g.up();
    await t.pumpAndSettle();
    expect(c.value, initial);
    expect(change, isEmpty);
    expect(end, isEmpty);
    expect(cancel, [initial]);
  });
}
