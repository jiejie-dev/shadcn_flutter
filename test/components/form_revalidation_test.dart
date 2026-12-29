import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

class _Dynamic extends ValidatorBuilder<String> {
  _Dynamic(super.builder);
  @override
  bool shouldRevalidate(FormKey source) =>
      source == const FormKey<String>('source');
}

class _TrackingController extends FormController {
  int passes = 0;
  @override
  void revalidate(BuildContext context, FormValidationMode state) {
    passes++;
    super.revalidate(context, state);
  }
}

void main() {
  const key = FormKey<String>('input');
  const source = FormKey<String>('source');
  const mode = FormValidationMode.changed;
  const error = InvalidResult('failed', state: mode);
  late FormController c;
  late int submitted;
  setUp(() {
    c = FormController();
    submitted = 0;
  });
  Widget page(
    Validator<String> rule, {
    String value = 'abc',
    bool showSource = false,
  }) => ShadcnApp(
    home: Form(
      controller: c,
      onSubmit: (_, _) => submitted++,
      child: Column(
        children: [
          const Text('send'),
          if (showSource)
            const FormEntry<String>(
              key: source,
              child: TextField(initialValue: 'abc'),
            ),
          FormEntry<String>(
            key: key,
            validator: rule,
            child: TextField(initialValue: value),
          ),
        ],
      ),
    ),
  );

  for (final async in [true, false]) {
    testWidgets('manual revalidation cancels old submit, async=$async', (
      t,
    ) async {
      final pending = Completer<ValidationResult?>();
      final newer = Completer<ValidationResult?>();
      int phase = 0;
      await t.pumpWidget(
        page(
          ValidatorBuilder<String>(
            (_) => switch (phase) {
              0 => pending.future,
              1 => async ? newer.future : error,
              _ => null,
            },
          ),
        ),
      );
      final x = t.element(find.text('send'));
      final first = x.submitForm();
      phase = 1;
      c.revalidate(x, mode);
      pending.complete(const ReplaceResult<String>('stale', state: mode));
      await t.pump();
      expect((await first).cancelled, isTrue);
      expect(submitted, 0);
      if (async) newer.complete(error);
      await t.pumpAndSettle();
      expect(c.getSyncError(key), isA<InvalidResult>());
      expect(c.getValue(key), 'abc');
      phase = 2;
      expect((await x.submitForm()).cancelled, isFalse);
      expect(submitted, 1);
    });
    for (final value in ['abc', ' abc ']) {
      testWidgets(
        'normalization continues to remaining rules async=$async value="$value"',
        (t) async {
          int calls = 0;
          final normalize = ValidatorBuilder<String>((v) {
            final result = ReplaceResult<String>(v!.trim(), state: mode);
            return async ? Future<ValidationResult?>.value(result) : result;
          });
          final reject = ValidatorBuilder<String>((v) {
            calls++;
            expect(v, 'abc');
            return error;
          });
          await t.pumpWidget(page(normalize & reject, value: value));
          await t.pumpAndSettle();
          calls = 0;
          final result = await t.element(find.text('send')).submitForm();
          expect(result.errors[key], isA<InvalidResult>());
          expect(submitted, 0);
          expect(calls, 1);
        },
      );
    }
  }
  testWidgets('replacing and removing dependency rules updates reverse index', (
    t,
  ) async {
    var calls = 0;
    ValidationResult? rule(String? v) {
      calls++;
      return null;
    }

    final indexed = ValidationMode<String>(
      OrValidator<String>([
        ValidatorBuilder<String>(rule, dependencies: const [source, source]),
      ]),
    );
    Future<void> edit(String value, int count) async {
      calls = 0;
      await t.enterText(find.byType(EditableText).first, value);
      await t.pumpAndSettle();
      expect(calls, count);
    }

    await t.pumpWidget(page(indexed, showSource: true));
    await edit('first', 1);
    await t.pumpWidget(page(ValidatorBuilder<String>(rule), showSource: true));
    await edit('second', 0);
    await t.pumpWidget(page(_Dynamic(rule), showSource: true));
    await edit('third', 1);
    await t.pumpWidget(page(indexed, showSource: true));
    await edit('fourth', 1);
    calls = 0;
    await t.pumpWidget(page(indexed));
    await t.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets(
    'mount and detach batch notifications; stale work skips disposal',
    (t) async {
      int notifications = 0;
      c.addListener(() => notifications++);
      Widget tree(int n) => ShadcnApp(
        home: Form(
          controller: c,
          child: Column(
            children: [
              for (var i = 0; i < n; i++)
                FormEntry<String>(
                  key: FormKey<String>(i),
                  child: const SizedBox(
                    height: 3,
                    child: TextField(initialValue: 'abc'),
                  ),
                ),
            ],
          ),
        ),
      );
      await t.pumpWidget(tree(100));
      expect(notifications, 1);
      await t.pumpWidget(tree(0));
      expect(notifications, 2);
      expect(c.values, isEmpty);
      await t.pumpWidget(const SizedBox());
      c.dispose();
      await t.pump();
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('submit dispatches through the public controller on each pass', (
    t,
  ) async {
    final custom = _TrackingController();
    c = custom;
    await t.pumpWidget(
      page(
        ValidationMode<String>(
          ValidatorBuilder<String>(
            (v) async => v == 'abc'
                ? const ReplaceResult<String>('final', state: mode)
                : null,
          ),
          mode: const {FormValidationMode.submitted},
        ),
      ),
    );
    final result = await t.element(find.text('send')).submitForm();
    expect(custom.passes, 2);
    expect(result.cancelled, isFalse);
    expect(result.values[key], 'final');
    expect(submitted, 1);
    await t.pumpAndSettle();
  });
}
