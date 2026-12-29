import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  const k = FormKey<String>('target'), source = FormKey<String>('source');
  const bad = InvalidResult('bad', state: FormValidationMode.changed);
  late FormController c;
  late int count;
  setUp(() {
    c = FormController();
    count = 0;
  });
  Widget page(
    Validator<String>? v, {
    bool show = true,
    bool withSource = false,
    bool retain = false,
  }) => ShadcnApp(
    home: Form(
      controller: c,
      onSubmit: (_, _) => count++,
      child: Column(
        children: [
          const Text('send'),
          FormEntry<String>(
            key: k,
            validator: v,
            retainValueOnUnmount: retain,
            child: show
                ? const TextField(initialValue: 'abc')
                : const SizedBox(),
          ),
          if (withSource)
            const FormEntry<String>(
              key: source,
              child: TextField(initialValue: 'different'),
            ),
        ],
      ),
    ),
  );

  for (final mode in [
    'revalidate',
    'edit',
    'detach',
    'dispose',
    'swap',
    'unmount',
  ]) {
    testWidgets('submit cancels immediately on $mode', (t) async {
      final gate = Completer<ValidationResult?>();
      bool reject = false;
      final validator = ValidatorBuilder<String>(
        (_) => reject ? bad : gate.future,
      );
      await t.pumpWidget(page(validator));
      final x = t.element(find.text('send'));
      final f = x.submitForm();
      expect(x.submitForm(), same(f));
      SubmissionResult? result;
      Future<SubmissionResult>.value(f).then((v) => result = v);
      await t.pump();
      expect(result, isNull);
      reject = true;
      switch (mode) {
        case 'revalidate':
          c.revalidate(x, FormValidationMode.changed);
        case 'edit':
          await t.enterText(find.byType(EditableText), 'changed');
        case 'detach':
          await t.pumpWidget(page(validator, show: false));
        case 'dispose':
          c.dispose();
        case 'swap':
          c = FormController();
          await t.pumpWidget(page(validator));
        case 'unmount':
          await t.pumpWidget(const SizedBox());
      }
      await t.pump();
      expect(result?.cancelled, isTrue);
      expect(result?.values[k], 'abc');
      expect(count, 0);
      final errors = Map.of(result!.errors);
      gate.complete(
        const ReplaceResult<String>(
          'late',
          state: FormValidationMode.submitted,
        ),
      );
      await t.pumpAndSettle();
      expect(result!.errors, errors);
      expect(count, 0);
      expect(c.values[k], isNot('late'));
      if (mode == 'edit' || mode == 'revalidate') {
        expect(c.getSyncError(k), isA<InvalidResult>());
      }
    });
  }
  testWidgets('obsolete validator cannot clear a newer pending submit', (
    t,
  ) async {
    final old = Completer<ValidationResult?>();
    final fresh = Completer<ValidationResult?>();
    await t.pumpWidget(
      page(
        ValidatorBuilder<String>(
          (value) => value == 'abc' ? old.future : fresh.future,
        ),
      ),
    );
    final x = t.element(find.text('send'));
    final first = x.submitForm();
    await t.enterText(find.byType(EditableText), 'next');
    final next = x.submitForm();
    await t.pump();
    expect((await first).cancelled, isTrue);
    old.complete(bad);
    await t.pump();
    expect(x.submitForm(), same(next));
    fresh.complete(null);
    await t.pumpAndSettle();
    expect((await next).cancelled, isFalse);
    expect(count, 1);
  });
  for (final retain in [true, false]) {
    testWidgets('hidden supplier retains only when requested retain=$retain', (
      t,
    ) async {
      await t.pumpWidget(page(null, retain: retain));
      await t.pumpWidget(page(null, show: false, retain: retain));
      await t.pumpAndSettle();
      final state = t.state<FormEntryState>(find.byKey(k));
      state.revalidate();
      await t.pump();
      final f = await t.element(find.text('send')).submitForm();
      expect(f.values, retain ? {k: 'abc'} : isEmpty);
      expect(count, 1);
    });
  }
  testWidgets('explicit null stays registered after revalidation', (t) async {
    await t.pumpWidget(page(null, show: false));
    final state = t.state<FormEntryState>(find.byKey(k));
    state.reportNewFormValue<String>(null);
    state.revalidate();
    await t.pump();
    expect(c.values, {k: null});
  });
  testWidgets('late source keeps changed-only validation active', (t) async {
    const rule = ValidationMode<String>(
      CompareWith<String>.equal(source),
      mode: {FormValidationMode.changed},
    );
    await t.pumpWidget(page(rule));
    await t.enterText(find.byType(EditableText), 'changed');
    await t.pumpAndSettle();
    expect(c.getSyncError(k), isA<InvalidResult>());
    await t.pumpWidget(page(rule, withSource: true));
    await t.pumpAndSettle();
    expect(c.getSyncError(k), isA<InvalidResult>());
    await t.enterText(find.byType(EditableText).last, 'changed');
    await t.pumpAndSettle();
    expect(c.getSyncError(k), isNull);
  });
  for (final mode in ['edit', 'manual', 'earlier', 'async']) {
    testWidgets('dependent sees normalized value once on $mode', (t) async {
      final seen = <Object?>[];
      final target = ValidatorBuilder<String>((_) {
        seen.add(c.values[source]);
        return null;
      }, dependencies: [source]);
      final gate = Completer<ValidationResult?>();
      bool normalize = false;
      const replacement = ReplaceResult<String>(
        'normalized',
        state: FormValidationMode.changed,
      );
      final from = ValidatorBuilder<String>((v) {
        if (!normalize || v == 'normalized') return null;
        if (mode == 'async') return gate.future;
        return replacement;
      });
      final a = FormEntry<String>(
        key: source,
        validator: from,
        child: const TextField(initialValue: 'start'),
      );
      final b = FormEntry<String>(
        key: k,
        validator: target,
        child: const TextField(initialValue: 'abc'),
      );
      await t.pumpWidget(
        ShadcnApp(
          home: Form(
            controller: c,
            child: Column(children: mode == 'earlier' ? [b, a] : [a, b]),
          ),
        ),
      );
      await t.pumpAndSettle();
      seen.clear();
      normalize = true;
      if (mode == 'edit' || mode == 'async') {
        await t.enterText(find.byType(EditableText).first, 'edit');
        if (mode == 'async') {
          await t.pump();
          gate.complete(replacement);
        }
      } else {
        c.revalidate(t.element(find.byKey(k)), FormValidationMode.changed);
      }
      await t.pumpAndSettle();
      expect(c.values[source], 'normalized');
      expect(seen, [
        if (mode == 'earlier') 'start',
        if (mode == 'async') 'edit',
        'normalized',
      ]);
    });
  }

  for (final invalid in [false, true]) {
    testWidgets(
      'unrelated edit clears waiting and restores prior error=$invalid',
      (t) async {
        final gate = Completer<ValidationResult?>();
        bool submitting = false;
        final rule = ValidatorBuilder<String>((_) {
          if (submitting) return gate.future;
          return invalid ? bad : null;
        });
        await t.pumpWidget(
          ShadcnApp(
            home: Form(
              controller: c,
              onSubmit: (_, _) => count++,
              child: Column(
                children: [
                  const SubmitButton(
                    loading: Text('waiting'),
                    child: Text('ready'),
                  ),
                  FormEntry<String>(
                    key: k,
                    validator: rule,
                    child: const TextField(initialValue: 'a'),
                  ),
                  const FormEntry<String>(
                    key: source,
                    child: TextField(initialValue: 'b'),
                  ),
                ],
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final x = t.element(find.byType(SubmitButton));
        final prior = c.getSyncError(k);
        submitting = true;
        final first = x.submitForm();
        await t.pumpAndSettle();
        expect(find.text('waiting'), findsOneWidget);
        await t.enterText(find.byType(EditableText).last, 'changed');
        await t.pumpAndSettle();
        expect((await first).cancelled, isTrue);
        expect(c.getSyncError(k), same(prior));
        expect(c.errors.values.whereType<WaitingResult>(), isEmpty);
        expect(find.text('waiting'), findsNothing);
        expect(count, 0);
        if (!invalid) {
          submitting = false;
          final retry = await x.submitForm();
          expect(retry.cancelled, isFalse);
          expect(count, 1);
        }
        gate.complete(
          const ReplaceResult<String>(
            'expired',
            state: FormValidationMode.submitted,
          ),
        );
        await t.pumpAndSettle();
        expect(c.getValue(k), 'a');
        expect(c.getSyncError(k), same(prior));
        expect(count, invalid ? 0 : 1);
      },
    );
  }
  testWidgets('cancelling does not erase a completed sibling error', (t) async {
    final gate = Completer<ValidationResult?>();
    bool submitting = false;
    final rule = ValidatorBuilder<String>(
      (_) => submitting ? gate.future : null,
    );
    await t.pumpWidget(
      ShadcnApp(
        home: Form(
          controller: c,
          child: Column(
            children: [
              const Text('submit'),
              FormEntry<String>(
                key: k,
                validator: rule,
                child: const TextField(initialValue: 'a'),
              ),
              FormEntry<String>(
                key: source,
                validator: ValidatorBuilder<String>((_) => bad),
                child: const TextField(initialValue: 'b'),
              ),
              const FormEntry<String>(
                key: FormKey<String>('other'),
                child: TextField(initialValue: 'c'),
              ),
            ],
          ),
        ),
      ),
    );
    submitting = true;
    final f = t.element(find.text('submit')).submitForm();
    await t.pump();
    await t.enterText(find.byType(EditableText).last, 'edited');
    await t.pumpAndSettle();
    expect((await f).cancelled, isTrue);
    expect(c.errors.keys, [source]);
    gate.complete(bad);
    await t.pumpAndSettle();
    expect(c.errors.keys, [source]);
  });
}
