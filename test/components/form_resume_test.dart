import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const a = FormKey<String>('a'), b = FormKey<String>('b');
  const error = InvalidResult('invalid', state: FormValidationMode.initial);
  for (final early in [true, false]) {
    for (final mode in [
      'error',
      'syncSibling',
      'fastSibling',
      'replace',
      'valid',
      'edited',
      'success',
      'dispose',
    ]) {
      testWidgets('previous check $mode finishes before cancellation=$early', (
        t,
      ) async {
        final c = FormController();
        addTearDown(c.dispose);
        final normal = Completer<ValidationResult?>(),
            submit = Completer<ValidationResult?>();
        var submitting = false, requests = 0, saved = 0;
        final validator = ValidatorBuilder<String>((v) {
          if (v != 'original') return null;
          if (submitting) {
            if (mode == 'syncSibling') return null;
            if (mode == 'fastSibling') return Future<ValidationResult?>.value();
            return submit.future;
          }
          requests++;
          return normal.future;
        });
        await t.pumpWidget(
          ShadcnApp(
            home: Form(
              controller: c,
              onSubmit: (_, _) => saved++,
              child: Column(
                children: [
                  const Text('submit'),
                  FormEntry<String>(
                    key: a,
                    validator: validator,
                    child: const TextField(initialValue: 'original'),
                  ),
                  FormEntry<String>(
                    key: b,
                    validator: ValidatorBuilder<String>(
                      (v) => submitting && mode.endsWith('Sibling')
                          ? submit.future
                          : null,
                    ),
                    child: const TextField(initialValue: 'b'),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final original = c.getError(a);
        expect(c.getSyncError(a), isA<WaitingResult>());
        submitting = true;
        final future = t.element(find.text('submit')).submitForm();
        await t.pump();
        void resolve() => normal.complete(
          mode == 'valid'
              ? null
              : (mode == 'error' || mode.endsWith('Sibling'))
              ? error
              : const ReplaceResult<String>(
                  'corrected',
                  state: FormValidationMode.initial,
                ),
        );
        if (early) {
          resolve();
          await t.pumpAndSettle();
          expect(c.getValue(a), 'original');
        }
        submitting = false;
        if (mode == 'success') {
          submit.complete(null);
        } else if (mode == 'dispose') {
          await t.pumpWidget(const SizedBox());
        } else {
          await t.enterText(
            mode == 'edited'
                ? find.byType(EditableText).first
                : find.byType(EditableText).last,
            'new',
          );
        }
        await t.pumpAndSettle();
        expect((await future).cancelled, mode != 'success');
        if (!early) {
          if (!['edited', 'dispose', 'success'].contains(mode)) {
            expect(c.getError(a), same(original));
          }
          resolve();
        }
        if (mode != 'success') {
          submit.complete(
            const ReplaceResult<String>(
              'expired',
              state: FormValidationMode.submitted,
            ),
          );
        }
        await t.pumpAndSettle();
        expect(requests, 1);
        expect(saved, mode == 'success' ? 1 : 0);
        expect(c.getValue(a), switch (mode) {
          'replace' => 'corrected',
          'edited' => 'new',
          'dispose' => null,
          _ => 'original',
        });
        expect(
          c.getSyncError(a),
          (mode == 'error' || mode.endsWith('Sibling'))
              ? isA<InvalidResult>()
              : isNull,
        );
      });
    }
  }
}
