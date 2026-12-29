import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const key = FormKey<String>('input');
  const source = FormKey<String>('source');
  late FormController c;
  late TextEditingController text;
  setUp(() {
    c = FormController();
    text = TextEditingController(text: 'original');
  });
  Widget page(
    Validator<String>? validator, {
    bool showSource = false,
    FormController? controller,
  }) => ShadcnApp(
    home: Form(
      controller: controller ?? c,
      child: Column(
        children: [
          const Text('submit'),
          if (showSource)
            const FormEntry<String>(
              key: source,
              child: TextField(initialValue: 'x'),
            ),
          FormEntry<String>(
            key: key,
            validator: validator,
            child: TextField(controller: text),
          ),
        ],
      ),
    ),
  );
  for (final change in [
    'none',
    'remove',
    'replace',
    'edit',
    'controller',
    'dependency',
    'dispose',
  ]) {
    testWidgets('pending replacement when $change', (t) async {
      final gate = Completer<ValidationResult?>();
      final v = ValidatorBuilder<String>(
        (v) => v == 'typed' ? gate.future : null,
        dependencies: const [source],
      );
      await t.pumpWidget(page(v, showSource: change == 'dependency'));
      await t.enterText(find.byType(EditableText).last, 'typed');
      await t.pump();
      switch (change) {
        case 'remove':
          await t.pumpWidget(page(null));
        case 'replace':
          await t.pumpWidget(page(const LengthValidator(min: 8)));
        case 'edit':
          await t.enterText(find.byType(EditableText), 'later');
        case 'controller':
          await t.pumpWidget(page(null, controller: FormController()));
        case 'dependency':
          await t.pumpWidget(page(v));
        case 'dispose':
          await t.pumpWidget(const SizedBox());
      }
      gate.complete(
        const ReplaceResult<String>(
          'replacement',
          state: FormValidationMode.changed,
        ),
      );
      await t.pump();
      await t.pump();
      expect(
        text.text,
        change == 'none'
            ? 'replacement'
            : change == 'edit'
            ? 'later'
            : 'typed',
      );
      await t.pumpWidget(const SizedBox());
      text.dispose();
      c.dispose();
    });
  }
  testWidgets(
    'sync errors carry key at attach, dependency update, submit and revalidate',
    (t) async {
      const v = CompareWith<String>.equal(source);
      await t.pumpWidget(page(v, showSource: true));
      void verify() {
        expect(c.getSyncError(key)!.key, key);
        expect(c.errors[key]!.key, key);
        expect((c.validities[key] as InvalidResult).key, key);
      }

      verify();
      await t.pumpWidget(page(v));
      verify();
      final context = t.element(find.text('submit'));
      c.revalidate(context, FormValidationMode.changed);
      verify();
      final result = await context.submitForm();
      expect(result.errors[key]!.key, key);
      verify();
    },
  );
  for (final throws in [true, false]) {
    testWidgets(
      'pending result and error carry key even on exception=$throws',
      (t) async {
        final gate = Completer<ValidationResult?>();
        await t.pumpWidget(page(ValidatorBuilder<String>((_) => gate.future)));
        final pending = c.getError(key);
        expect(c.getSyncError(key)!.key, key);
        if (throws) {
          gate.completeError(Exception('bad'));
        } else {
          gate.complete(
            const InvalidResult('error', state: FormValidationMode.initial),
          );
        }
        await t.pump();
        expect((await pending)!.key, key);
        expect(c.errors[key]!.key, key);
      },
    );
  }
}
