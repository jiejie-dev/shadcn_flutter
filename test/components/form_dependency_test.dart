import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const source = FormKey<String>('source');
  const target = FormKey<String>('target');
  late FormController controller;
  late int submissions;
  setUp(() {
    controller = FormController();
    submissions = 0;
  });
  Widget form(Validator<String> validator, {bool show = true}) => ShadcnApp(
    home: Form(
      controller: controller,
      onSubmit: (_, _) => submissions++,
      child: Column(
        children: [
          const Text('submit'),
          if (show)
            const FormEntry<String>(
              key: source,
              child: TextField(initialValue: 'abc'),
            ),
          FormEntry<String>(
            key: target,
            validator: validator,
            child: const TextField(initialValue: 'abc'),
          ),
        ],
      ),
    ),
  );

  test(
    'validator equality includes generic type, callback and dependencies',
    () {
      ValidationResult? check(String? v) => null;
      bool testValue(String? v) => true;
      ValidatorBuilder<String> make(FormKey key) =>
          ValidatorBuilder<String>(check, dependencies: [key]);
      expect(make(source), make(source));
      expect(make(source).hashCode, make(source).hashCode);
      expect(make(source), isNot(make(target)));
      expect(make(source), isNot(ValidatorBuilder<int>((_) => null)));
      expect(
        ConditionalValidator<String>(
          testValue,
          message: 'x',
          dependencies: const [source],
        ),
        isNot(
          ConditionalValidator<String>(
            testValue,
            message: 'x',
            dependencies: const [target],
          ),
        ),
      );
    },
  );

  testWidgets('stable typed builder rebuild preserves pending submit', (
    t,
  ) async {
    final gate = Completer<ValidationResult?>();
    Future<ValidationResult?> validate(String? v) => gate.future;
    Widget page() => form(ValidatorBuilder<String>(validate));
    await t.pumpWidget(page());
    final result = t.element(find.text('submit')).submitForm();
    await t.pumpWidget(page());
    gate.complete(null);
    await t.pump();
    expect((await result).cancelled, isFalse);
    expect(submissions, 1);
  });

  testWidgets(
    'replacing async builder cancels pending submit and keeps new error',
    (t) async {
      final gate = Completer<ValidationResult?>();
      await t.pumpWidget(form(ValidatorBuilder<String>((_) => gate.future)));
      final result = t.element(find.text('submit')).submitForm();
      await t.pumpWidget(
        form(
          ValidatorBuilder<String>(
            (_) => const InvalidResult(
              'changed',
              state: FormValidationMode.changed,
            ),
          ),
        ),
      );
      gate.complete(null);
      await t.pump();
      expect((await result).cancelled, isTrue);
      expect(controller.getSyncError(target), isA<InvalidResult>());
      expect(submissions, 0);
    },
  );

  testWidgets(
    'removing source invalidates CompareWith before submit, restoring source clears it',
    (t) async {
      const validator = CompareWith<String>.equal(source);
      await t.pumpWidget(form(validator));
      expect(controller.getSyncError(target), isNull);
      await t.pumpWidget(form(validator, show: false));
      expect(controller.getSyncError(target), isA<InvalidResult>());
      await t.pumpWidget(form(validator));
      expect(controller.getSyncError(target), isNull);
    },
  );

  testWidgets(
    'dependency-only change takes effect, stale future cannot overwrite detach result',
    (t) async {
      final stale = Completer<ValidationResult?>();
      final fresh = Completer<ValidationResult?>();
      Future<ValidationResult?> validate(String? _) =>
          controller.values.containsKey(source) ? stale.future : fresh.future;
      await t.pumpWidget(form(ValidatorBuilder<String>(validate)));
      final dependent = ValidatorBuilder<String>(
        validate,
        dependencies: const [source],
      );
      await t.pumpWidget(form(dependent));
      await t.pumpWidget(form(dependent, show: false));
      expect(controller.getSyncError(target), isA<WaitingResult>());
      fresh.complete(
        const InvalidResult('missing', state: FormValidationMode.changed),
      );
      await t.pump();
      stale.complete(null);
      await t.pump();
      expect(controller.getSyncError(target), isA<InvalidResult>());
      await t.pumpWidget(form(dependent));
      await t.pump();
      expect(controller.getSyncError(target), isNull);
    },
  );

  test(
    'submission hash is stable for unordered maps and respects cancellation',
    () {
      const error = InvalidResult('bad', state: FormValidationMode.changed);
      final a = SubmissionResult(
        {source: 'a', target: null},
        {source: error, target: error},
      );
      final b = SubmissionResult(
        {target: null, source: 'a'},
        {target: error, source: error},
      );
      expect(a, b);
      expect(a.hashCode, a.hashCode);
      expect(a.hashCode, b.hashCode);
      expect({a: 'found'}[b], 'found');
      expect({a, b}, hasLength(1));
      expect(a, isNot(SubmissionResult(a.values, a.errors, cancelled: true)));
    },
  );
}
