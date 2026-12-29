import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const a = FormKey<String>('a'), b = FormKey<String>('b');
  for (final mode in [
    'direct',
    'wrapped',
    'cross',
    'invalid',
    'retry',
    'cancel',
    'replace',
  ]) {
    testWidgets('reuse pending validation $mode', (t) async {
      final c = FormController();
      addTearDown(c.dispose);
      final first = Completer<ValidationResult?>();
      var submitting = false, saved = 0;
      FutureOr<ValidationResult?>? previous;
      await t.pumpWidget(
        ShadcnApp(
          home: Form(
            controller: c,
            onSubmit: (_, _) => saved++,
            child: Column(
              children: [
                const Text('send'),
                FormEntry<String>(
                  key: a,
                  validator: ValidatorBuilder<String>((v) {
                    if (v != 'a') return null;
                    if (!submitting) return first.future;
                    if (mode == 'cross') return null;
                    if (mode == 'wrapped') {
                      return Future<ValidationResult?>.value(
                        previous,
                      ).then((v) => v);
                    }
                    return previous;
                  }),
                  child: const TextField(initialValue: 'a'),
                ),
                FormEntry<String>(
                  key: b,
                  validator: ValidatorBuilder<String>(
                    (v) => submitting && mode == 'cross' ? previous : null,
                  ),
                  child: const TextField(initialValue: 'b'),
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      previous = c.getError(a);
      submitting = true;
      final context = t.element(find.text('send'));
      SubmissionResult? result;
      final pending = context.submitForm();
      expect(context.submitForm(), same(pending));
      Future.value(pending).then((v) => result = v);
      if (mode == 'cancel' || mode == 'retry') {
        await t.enterText(find.byType(EditableText).last, 'edited');
        await t.pumpAndSettle();
        expect(result?.cancelled, true);
        if (mode == 'retry') {
          result = null;
          Future.value(context.submitForm()).then((v) => result = v);
        }
      }
      first.complete(switch (mode) {
        'invalid' || 'cancel' => const InvalidResult(
          'error',
          state: FormValidationMode.initial,
        ),
        'replace' => const ReplaceResult<String>(
          'fixed',
          state: FormValidationMode.initial,
        ),
        _ => null,
      });
      await t.pumpAndSettle();
      expect(result, isNotNull);
      expect(
        c.getSyncError(a),
        ['invalid', 'cancel'].contains(mode) ? isA<InvalidResult>() : isNull,
      );
      expect(saved, ['invalid', 'cancel'].contains(mode) ? 0 : 1);
      expect(c.getValue(a), mode == 'replace' ? 'fixed' : 'a');
    });
  }

  testWidgets('immediate retry can be cancelled after original error arrived', (
    t,
  ) async {
    final c = FormController();
    addTearDown(c.dispose);
    final normal = Completer<ValidationResult?>();
    final network = Completer<ValidationResult?>();
    var submitting = false;
    await t.pumpWidget(
      ShadcnApp(
        home: Form(
          controller: c,
          child: Column(
            children: [
              const Text('send'),
              FormEntry<String>(
                key: a,
                validator: ValidatorBuilder<String>(
                  (_) => submitting ? network.future : normal.future,
                ),
                child: const TextField(initialValue: 'a'),
              ),
              const FormEntry<String>(
                key: b,
                child: TextField(initialValue: 'b'),
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    submitting = true;
    final ctx = t.element(find.text('send'));
    final other = t.state<FormEntryState>(find.byKey(b));
    final first = ctx.submitForm();
    normal.complete(
      const InvalidResult('error', state: FormValidationMode.initial),
    );
    await t.pumpAndSettle();
    other.reportNewFormValue('first');
    final second = ctx.submitForm();
    await t.pumpAndSettle();
    expect((await first).cancelled, isTrue);
    other.reportNewFormValue('second');
    await t.pumpAndSettle();
    expect((await second).cancelled, isTrue);
    network.complete(null);
    await t.pumpAndSettle();
    expect(c.getSyncError(a), isA<InvalidResult>());
  });
}
