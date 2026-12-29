import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const a = FormKey<String>('a'), b = FormKey<String>('b');
  const initial = FormValidationMode.initial;
  const replacement = ReplaceResult<String>('fixed', state: initial);
  for (final mode in [
    'cross',
    'wrapped',
    'chain',
    'crossChain',
    'multi',
    'invalid',
    'exception',
    'invalidChain',
    'reject',
    'cancel',
  ]) {
    testWidgets('covered validator preserves origin and value $mode', (
      t,
    ) async {
      final c = FormController();
      addTearDown(c.dispose);
      final first = Completer<ValidationResult?>();
      final cross = [
        'cross',
        'wrapped',
        'crossChain',
        'reject',
        'cancel',
      ].contains(mode);
      final chain = [
        'chain',
        'crossChain',
        'multi',
        'invalidChain',
      ].contains(mode);
      final saved = <FormMapValues>[];
      var submitting = false;
      FutureOr<ValidationResult?>? previous;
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
                    if (!submitting) {
                      if (mode == 'multi' && v == 'a') {
                        return const ReplaceResult<String>(
                          'middle',
                          state: initial,
                        );
                      }
                      if (chain && v != 'fixed') return replacement;
                      return first.future;
                    }
                    if (mode == 'reject' && v == 'fixed') {
                      return const InvalidResult(
                        'bad',
                        state: FormValidationMode.submitted,
                      );
                    }
                    if (cross || v != 'a') return null;
                    return previous;
                  }),
                  child: const TextField(initialValue: 'a'),
                ),
                FormEntry<String>(
                  key: b,
                  validator: ValidatorBuilder<String>((v) {
                    if (!submitting || !cross || v != 'b') return null;
                    if (mode == 'wrapped') {
                      return Future<ValidationResult?>.value(
                        previous,
                      ).then((r) => r);
                    }
                    return previous;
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
      final context = t.element(find.text('submit'));
      SubmissionResult? result;
      Future.value(context.submitForm()).then((v) => result = v);
      if (mode == 'cancel') {
        await t.enterText(find.byType(EditableText).first, 'edited');
      }
      if (mode == 'exception') {
        first.completeError(Exception('failed'));
      } else if (mode.startsWith('invalid')) {
        first.complete(const InvalidResult('bad', state: initial));
      } else {
        first.complete(chain ? null : replacement);
      }
      await t.pumpAndSettle();
      expect(result, isNotNull);
      expect(c.getValue(b), 'b');
      if (mode == 'cancel') {
        expect(result!.cancelled, isTrue);
        expect(c.getValue(a), 'edited');
        expect(saved, isEmpty);
        return;
      }
      final exposed = await previous;
      expect(exposed?.key, a);
      if (mode.startsWith('invalid') ||
          mode == 'exception' ||
          mode == 'reject') {
        expect(saved, isEmpty);
        expect(c.getSyncError(a), isA<InvalidResult>());
        expect(c.getValue(a), mode == 'reject' ? 'fixed' : 'a');
      } else {
        expect(exposed, isA<ReplaceResult<String>>());
        expect(saved.single, {a: 'fixed', b: 'b'});
        expect(c.values, saved.single);
        expect(c.errors, isEmpty);
      }
    });
  }
}
