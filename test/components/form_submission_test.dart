import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const key = FormKey<String>('field');
  late FormController controller;
  late List<Object?> submitted;
  setUp(() {
    controller = FormController();
    submitted = [];
  });
  Widget form({
    bool show = true,
    String value = 'abc',
    Validator<String>? validator,
    Key? wrapper,
  }) => ShadcnApp(
    home: Form(
      controller: controller,
      onSubmit: (_, values) => submitted.add(values[key]),
      child: Column(
        children: [
          const Text('submit'),
          if (show)
            KeyedSubtree(
              key: wrapper,
              child: FormEntry<String>(
                key: key,
                validator: validator,
                child: TextField(initialValue: value),
              ),
            ),
        ],
      ),
    ),
  );
  testWidgets('mixed sync and async validators collect both errors', (t) async {
    const second = FormKey<String>('second');
    final pending = Completer<ValidationResult?>();
    await t.pumpWidget(
      ShadcnApp(
        home: Form(
          controller: controller,
          onSubmit: (_, _) => fail('invalid submission'),
          child: Column(
            children: [
              const Text('submit'),
              const FormEntry<String>(
                key: key,
                validator: NotEmptyValidator(),
                child: TextField(),
              ),
              FormEntry<String>(
                key: second,
                validator: ValidatorBuilder<String>((_) => pending.future),
                child: const TextField(),
              ),
            ],
          ),
        ),
      ),
    );
    final result = t.element(find.text('submit')).submitForm();
    pending.complete(
      const InvalidResult('invalid', state: FormValidationMode.submitted),
    );
    await t.pump();
    expect((await result).errors.keys, unorderedEquals([key, second]));
  });
  testWidgets('changing validator rechecks the current typed field value', (
    t,
  ) async {
    await t.pumpWidget(form());
    await t.pumpWidget(form(validator: const LengthValidator(min: 5)));
    expect(controller.getSyncError(key), isA<InvalidResult>());
    expect(controller.getValue(key), 'abc');
    await t.pumpWidget(form());
    expect(controller.getSyncError(key), isNull);
  });
  testWidgets('sync errors block submission and attach to field', (t) async {
    await t.pumpWidget(form(value: '', validator: const NotEmptyValidator()));
    final result = await t.element(find.text('submit')).submitForm();
    expect(result.errors[key]?.key, key);
    expect(submitted, isEmpty);
  });
  testWidgets('unmounted fields and errors are removed', (t) async {
    await t.pumpWidget(form(validator: const LengthValidator(min: 4)));
    await t.pumpWidget(form(show: false));
    final result = await t.element(find.text('submit')).submitForm();
    expect(result.values, isEmpty);
    expect(result.errors, isEmpty);
    expect(submitted, [null]);
  });
  testWidgets('replacement owns the same key after previous field unmounts', (
    t,
  ) async {
    await t.pumpWidget(form(wrapper: const ValueKey(1)));
    await t.pumpWidget(form(wrapper: const ValueKey(2), value: 'next'));
    expect(controller.getValue(key), 'next');
  });
  for (final change in ['same', 'edit', 'detach', 'dispose', 'exception']) {
    testWidgets('pending validation: $change', (t) async {
      final gate = Completer<ValidationResult?>();
      await t.pumpWidget(
        form(validator: ValidatorBuilder<String>((_) => gate.future)),
      );
      final context = t.element(find.text('submit'));
      final result = context.submitForm();
      expect(context.submitForm(), same(result));
      if (change == 'edit') await t.enterText(find.byType(TextField), 'next');
      if (change == 'detach') await t.pumpWidget(form(show: false));
      if (change == 'dispose') await t.pumpWidget(const SizedBox());
      if (change == 'exception') {
        gate.completeError(Exception());
      } else {
        gate.complete(null);
      }
      await t.pump();
      expect(
        (await result).cancelled,
        ['detach', 'edit', 'dispose'].contains(change),
      );
      expect((await result).errors.isEmpty, change != 'exception');
      expect(submitted, change == 'same' ? ['abc'] : []);
    });
  }
}
