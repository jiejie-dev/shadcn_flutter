import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const key = FormKey<String>('input');
  const source = FormKey<String>('source');
  const changed = FormValidationMode.changed;
  const submitted = FormValidationMode.submitted;
  const error = InvalidResult('failed', state: changed);
  const replace = ReplaceResult<String>('after', state: changed);
  late FormController c;
  late TextEditingController text;
  late List<Map<FormKey, Object?>> submissions;
  setUp(() {
    c = FormController();
    text = TextEditingController(text: 'before');
    submissions = [];
  });
  Widget page(
    Validator<String>? validator, {
    bool visible = true,
    bool retain = false,
    bool hasSource = false,
    int id = 0,
  }) => ShadcnApp(
    home: Form(
      controller: c,
      onSubmit: (_, values) => submissions.add(values),
      child: Column(
        children: [
          const Text('submit'),
          if (hasSource)
            const FormEntry<String>(
              key: source,
              child: TextField(initialValue: 'before'),
            ),
          FormEntry<String>(
            key: key,
            validator: validator,
            retainValueOnUnmount: retain,
            child: visible
                ? TextField(key: ValueKey(id), controller: text)
                : const SizedBox(),
          ),
        ],
      ),
    ),
  );
  Future<SubmissionResult> submit(WidgetTester t) async =>
      t.element(find.text('submit')).submitForm();

  for (final firstAsync in [false, true]) {
    for (final lastAsync in [false, true]) {
      testWidgets('OR rejects all failures ($firstAsync, $lastAsync)', (
        t,
      ) async {
        final a = ValidatorBuilder<String>(
          (_) => firstAsync ? Future.value(error) : error,
        );
        final b = ValidatorBuilder<String>(
          (_) => lastAsync ? Future.value(error) : error,
        );
        await t.pumpWidget(page(a | b));
        final result = await submit(t);
        expect(result.errors[key], isA<InvalidResult>());
        expect(submissions, isEmpty);
      });
    }
    testWidgets('OR short circuits after success ($firstAsync)', (t) async {
      final ok = ValidatorBuilder<String>(
        (_) => firstAsync ? Future<ValidationResult?>.value(null) : null,
      );
      final bad = ValidatorBuilder<String>((_) => fail('unreachable'));
      await t.pumpWidget(page(ok | bad));
      await submit(t);
      await t.pumpWidget(page(const OrValidator<String>([])));
      await submit(t);
      expect(submissions, hasLength(2));
    });
  }
  test('equivalent rule collections support hashed lookups', () {
    const rule = LengthValidator(min: 1);
    Set<Validator<String>> rules() => {
      OrValidator<String>([rule]),
      CompositeValidator<String>([rule]),
      ValidationMode<String>(rule, mode: {changed, submitted}),
    };
    expect(rules().containsAll(rules()), isTrue);
    expect(
      rules().contains(
        ValidationMode<String>(rule, mode: {submitted, changed}),
      ),
      isTrue,
    );
  });
  for (final negate in [true, false]) {
    testWidgets(
      'wrapped dependency reacts to edit, detach and restore ($negate)',
      (t) async {
        const equal = CompareWith<String>.equal(source);
        final v = ValidationMode<String>(
          negate ? const NotValidator<String>(equal) : equal,
        );
        await t.pumpWidget(page(v, hasSource: true));
        expect(c.getSyncError(key) != null, negate);
        await t.enterText(find.byType(EditableText).first, 'different');
        await t.pumpAndSettle();
        expect(c.getSyncError(key) != null, !negate);
        await t.pumpWidget(page(v));
        await t.pumpAndSettle();
        expect(c.getSyncError(key) != null, !negate);
        await t.pumpWidget(page(v, hasSource: true));
        await t.pumpAndSettle();
        expect(c.getSyncError(key) != null, negate);
      },
    );
  }
  for (final retain in [true, false]) {
    testWidgets('supplier unmount retains only by request ($retain)', (
      t,
    ) async {
      await t.pumpWidget(page(null, retain: retain));
      await t.pumpWidget(page(null, id: 1, retain: retain));
      expect(c.getValue(key), 'before');
      await t.pumpWidget(page(null, visible: false, retain: retain));
      expect((await submit(t)).values.containsKey(key), retain);
      await t.pumpWidget(page(null, visible: false));
      expect(c.values.containsKey(key), isFalse);
    });
  }
  testWidgets('unmount during submission invalidates pending replacement', (
    t,
  ) async {
    final gate = Completer<ValidationResult?>();
    final v = ValidatorBuilder<String>((_) => gate.future);
    await t.pumpWidget(page(v));
    final pending = submit(t);
    await t.pumpWidget(page(v, visible: false));
    gate.complete(replace);
    await t.pumpAndSettle();
    expect((await pending).cancelled, isTrue);
    expect(submissions, isEmpty);
    expect(c.values, isEmpty);
    expect(text.text, 'before');
  });
  for (final asyncRule in [true, false]) {
    for (final onlySubmit in [true, false]) {
      testWidgets(
        'chained replacement syncs widget and submission ($asyncRule, $onlySubmit)',
        (t) async {
          await t.pumpWidget(page(null));
          final rule = ValidatorBuilder<String>((v) {
            final next = v == 'before'
                ? const ReplaceResult<String>('middle', state: changed)
                : v == 'middle'
                ? replace
                : null;
            return asyncRule ? Future<ValidationResult?>.value(next) : next;
          });
          await t.pumpWidget(
            page(
              onlySubmit
                  ? ValidationMode<String>(rule, mode: {submitted})
                  : rule,
            ),
          );
          await t.pumpAndSettle();
          expect(text.text, onlySubmit ? 'before' : 'after');
          final result = await submit(t);
          await t.pumpAndSettle();
          expect(result.values[key], 'after');
          expect(submissions.single[key], 'after');
          expect(text.text, 'after');
        },
      );
    }
  }
  testWidgets('submit can share the active replacement future', (t) async {
    final gate = Completer<ValidationResult?>();
    await t.pumpWidget(
      page(ValidatorBuilder<String>((v) => v == 'before' ? gate.future : null)),
    );
    final pending = submit(t);
    gate.complete(replace);
    await t.pumpAndSettle();
    expect((await pending).values[key], 'after');
    expect(submissions.single[key], 'after');
  });
  testWidgets(
    'replacement cycles fail without committing intermediate values',
    (t) async {
      await t.pumpWidget(
        page(
          ValidatorBuilder<String>(
            (v) => v == 'before'
                ? replace
                : const ReplaceResult<String>('before', state: changed),
          ),
        ),
      );
      expect((await submit(t)).errors[key], isA<InvalidResult>());
      expect(text.text, 'before');
      expect(submissions, isEmpty);
    },
  );

  testWidgets('an invalid replacement target is not published', (t) async {
    await t.pumpWidget(
      page(ValidatorBuilder<String>((v) => v == 'before' ? replace : error)),
    );
    expect((await submit(t)).errors[key], isA<InvalidResult>());
    expect(c.getValue(key), 'before');
    expect(text.text, 'before');
    expect(submissions, isEmpty);
  });

  testWidgets('earlier dependency checks see the final submitted value', (
    t,
  ) async {
    await t.pumpWidget(
      ShadcnApp(
        home: Form(
          controller: c,
          onSubmit: (_, values) => submissions.add(values),
          child: Column(
            children: [
              const Text('submit'),
              const FormEntry<String>(
                key: source,
                validator: CompareWith<String>.equal(key),
                child: TextField(initialValue: 'after'),
              ),
              FormEntry<String>(
                key: key,
                validator: ValidationMode<String>(
                  ValidatorBuilder<String>(
                    (v) async => v == 'before' ? replace : null,
                  ),
                  mode: {submitted},
                ),
                child: TextField(controller: text),
              ),
            ],
          ),
        ),
      ),
    );
    expect(c.getSyncError(source), isA<InvalidResult>());
    expect((await submit(t)).errors, isEmpty);
    await t.pumpAndSettle();
    expect(submissions.single[key], 'after');
    expect(c.getSyncError(source), isNull);
  });

  testWidgets('cyclic dependency replacement settles with an error', (t) async {
    Widget field(FormKey<String> id, FormKey<String> other, bool inverse) =>
        FormEntry<String>(
          key: id,
          validator: ValidatorBuilder<String>((value) {
            final peer = c.getValue(other);
            if (peer == null) return null;
            final next = inverse ? (peer == 'a' ? 'b' : 'a') : peer;
            return next == value
                ? null
                : ReplaceResult<String>(next, state: changed);
          }, dependencies: [other]),
          child: const TextField(initialValue: 'a'),
        );
    await t.pumpWidget(
      ShadcnApp(
        home: Form(
          controller: c,
          child: Column(
            children: [field(source, key, false), field(key, source, true)],
          ),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.binding.hasScheduledFrame, isFalse);
    expect([
      c.getSyncError(source),
      c.getSyncError(key),
    ], contains(isA<InvalidResult>()));
  });

  testWidgets('manual revalidation can reuse a pending result', (t) async {
    final gate = Completer<ValidationResult?>();
    await t.pumpWidget(
      page(ValidatorBuilder<String>((v) => v == 'before' ? gate.future : null)),
    );
    c.revalidate(t.element(find.text('submit')), changed);
    gate.complete(replace);
    await t.pumpAndSettle();
    expect(c.getValue(key), 'after');
    expect(text.text, 'after');
  });
}
