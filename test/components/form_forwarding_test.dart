import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const a = FormKey<String>('a'), b = FormKey<String>('b');
  const sub = FormValidationMode.submitted;
  for (final source in [
    'borrow',
    'oldFirst',
    'newFirst',
    'oldInvalid',
    'oldMalformed',
    'newBeforeMalformed',
    'oldWrongKey',
    'newBeforeWrongKey',
    'newBeforeInvalid',
    'oldException',
    'sync',
    'reject',
  ]) {
    for (final normalize in [false, true]) {
      testWidgets('forwarding $source with borrower normalization $normalize', (
        t,
      ) async {
        final c = FormController();
        addTearDown(c.dispose);
        final first = Completer<ValidationResult?>();
        final newer = Completer<ValidationResult?>();
        FutureOr<ValidationResult?>? previous;
        var submitting = false;
        final saved = <FormMapValues>[];
        const replacement = ReplaceResult<String>('latest', state: sub);
        await t.pumpWidget(
          ShadcnApp(
            home: Form(
              controller: c,
              onSubmit: (_, v) => saved.add(v),
              child: Column(
                children: [
                  const Text('submit'),
                  FormEntry<String>(
                    key: a,
                    validator: ValidatorBuilder<String>((v) {
                      if (!submitting) return first.future;
                      if (v != 'a') return null;
                      return switch (source) {
                        'sync' => replacement,
                        'borrow' => null,
                        _ => newer.future,
                      };
                    }),
                    child: const TextField(initialValue: 'a'),
                  ),
                  FormEntry<String>(
                    key: b,
                    validator: ValidatorBuilder<String>((v) {
                      if (!submitting) return null;
                      if (normalize && v == 'b') {
                        return const ReplaceResult<String>(
                          'normalized',
                          state: sub,
                        );
                      }
                      return Future<ValidationResult?>.value(
                        previous,
                      ).then((v) => v);
                    }),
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
        SubmissionResult? result;
        Future.value(
          t.element(find.text('submit')).submitForm(),
        ).then((v) => result = v);
        if (source.startsWith('new')) {
          newer.complete(replacement);
          await t.idle();
        }
        if (source == 'oldException') {
          first.completeError(Exception('obsolete'));
        } else if (source.endsWith('WrongKey')) {
          first.complete(
            const ReplaceResult<String>.attached(
              'obsolete',
              key: b,
              state: FormValidationMode.initial,
            ),
          );
        } else if (source.endsWith('Malformed')) {
          first.complete(
            const ReplaceResult<int>(42, state: FormValidationMode.initial),
          );
        } else if (source.endsWith('Invalid')) {
          first.complete(
            const InvalidResult('obsolete', state: FormValidationMode.initial),
          );
        } else {
          first.complete(
            const ReplaceResult<String>(
              'fixed',
              state: FormValidationMode.initial,
            ),
          );
        }
        await t.idle();
        if (source.startsWith('old')) newer.complete(replacement);
        if (source == 'reject') {
          newer.complete(const InvalidResult('bad', state: sub));
        }
        await t.pumpAndSettle();
        expect(result?.cancelled, isFalse);
        expect(c.getValue(b), normalize ? 'normalized' : 'b');
        if (source == 'reject') {
          expect(c.getValue(a), 'a');
          expect(result!.errors.keys, [a]);
          expect(saved, isEmpty);
        } else {
          expect(c.getValue(a), source == 'borrow' ? 'fixed' : 'latest');
          expect(result!.errors, isEmpty);
          expect(c.errors, isEmpty);
          expect(saved.single, c.values);
        }
      });
    }
  }
}
