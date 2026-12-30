import 'dart:async';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

class _CustomFeature extends InputAutoCompleteFeature {
  const _CustomFeature({required super.querySuggestions})
    : super(child: const SizedBox());
}

void main() {
  for (final mode in ['empty', 'failed', 'blurred', 'same key', 'legacy']) {
    testWidgets('retry exhausted query after source change $mode', (t) async {
      final phase = ValueNotifier(0);
      addTearDown(phase.dispose);
      final calls = <int>[];
      await t.pumpWidget(
        ShadcnApp(
          home: ValueListenableBuilder<int>(
            valueListenable: phase,
            builder: (_, i, _) {
              Iterable<String> query(String text) {
                calls.add(i);
                if (i == 1) return ['apricot'];
                if (mode == 'failed') throw StateError('unavailable');
                return const [];
              }

              return TextField(
                features: [
                  if (mode == 'legacy')
                    InputFeature.autoComplete(
                      querySuggestions: query,
                      child: const SizedBox(),
                    )
                  else
                    InputAutoCompleteFeature.withSource(
                      sourceKey: mode == 'same key' ? 0 : i,
                      querySuggestions: query,
                      child: const SizedBox(),
                    ),
                ],
              );
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      final input = find.byType(EditableText).first;
      await t.enterText(input, 'a');
      await t.pumpAndSettle();
      if (mode == 'blurred') {
        t.widget<EditableText>(input).focusNode.unfocus();
        await t.pumpAndSettle();
      }
      phase.value = 1;
      await t.pumpAndSettle();
      final retry = mode == 'empty' || mode == 'failed';
      expect(calls, retry ? [0, 1] : [0]);
      expect(find.text('apricot'), retry ? findsOneWidget : findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  test('reuse only built-in suggestion states across constructors', () {
    List<String> query(String s) => [s];
    final plain = InputFeature.autoComplete(
      child: const SizedBox(),
      querySuggestions: query,
    );
    final keyed = InputAutoCompleteFeature.withSource(
      sourceKey: 1,
      child: const SizedBox(),
      querySuggestions: query,
    );
    final custom = _CustomFeature(querySuggestions: query);
    expect(InputFeature.canUpdate(plain, keyed), isTrue);
    expect(InputFeature.canUpdate(keyed, plain), isTrue);
    for (final builtIn in [plain, keyed]) {
      expect(InputFeature.canUpdate(builtIn, custom), isFalse);
      expect(InputFeature.canUpdate(custom, builtIn), isFalse);
    }
  });

  for (final mode in ['sync', 'async', 'lazy', 'future lazy', 'first query']) {
    testWidgets('failed suggestion provider clears and recovers $mode', (
      t,
    ) async {
      final phase = ValueNotifier(0);
      addTearDown(phase.dispose);
      final text = TextEditingController();
      addTearDown(text.dispose);
      Iterable<String> failed() sync* {
        yield 'partial';
        throw StateError('source unavailable');
      }

      await t.pumpWidget(
        ShadcnApp(
          home: ValueListenableBuilder<int>(
            valueListenable: phase,
            builder: (_, i, _) => Column(
              children: [
                TextField(
                  controller: text,
                  features: [
                    InputAutoCompleteFeature.withSource(
                      sourceKey: i,
                      child: const SizedBox(),
                      querySuggestions: (q) {
                        if (q != 'a') return ['apricot'];
                        if (i == 0 && mode != 'first query') return ['apple'];
                        return switch (mode) {
                          'async' => Future<Iterable<String>>.error(
                            StateError('source unavailable'),
                          ),
                          'lazy' => failed(),
                          'future lazy' => Future.value(failed()),
                          _ => throw StateError('source unavailable'),
                        };
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final input = find.byType(EditableText).first;
      await t.enterText(input, 'a');
      await t.pumpAndSettle();
      if (mode != 'first query') {
        expect(find.text('apple'), findsOneWidget);
        phase.value = 1;
        await t.pumpAndSettle();
      }
      expect(t.takeException(), isNull);
      expect(find.text('apple'), findsNothing);
      expect(find.text('partial'), findsNothing);
      expect(text.text, 'a');
      await t.enterText(input, 'ap');
      await t.pumpAndSettle();
      expect(find.text('apricot'), findsOneWidget);
    });
  }

  for (final startKeyed in [true, false]) {
    for (final pending in [false, true]) {
      testWidgets(
        'switch autocomplete constructor keyed $startKeyed pending $pending',
        (t) async {
          final phase = ValueNotifier(false);
          addTearDown(phase.dispose);
          final delayed = Completer<Iterable<String>>();
          var calls = 0;
          FutureOr<Iterable<String>> query(String q) {
            calls++;
            if (!phase.value) return pending ? delayed.future : ['apple'];
            return ['orange'];
          }

          await t.pumpWidget(
            ShadcnApp(
              home: ValueListenableBuilder<bool>(
                valueListenable: phase,
                builder: (_, changed, _) => Column(
                  children: [
                    TextField(
                      features: [
                        if (startKeyed != changed)
                          InputAutoCompleteFeature.withSource(
                            sourceKey: 'key',
                            querySuggestions: query,
                            child: const SizedBox(),
                          )
                        else
                          InputFeature.autoComplete(
                            querySuggestions: query,
                            child: const SizedBox(),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
          await t.pumpAndSettle();
          await t.enterText(find.byType(EditableText).first, 'a');
          await t.pumpAndSettle();
          expect(calls, 1);
          phase.value = true;
          await t.pumpAndSettle();
          if (pending) {
            delayed.completeError(StateError('stale'));
            await t.pumpAndSettle();
          }
          expect(t.takeException(), isNull);
          expect(calls, 2);
          expect(find.text('apple'), findsNothing);
          expect(find.text('orange'), findsOneWidget);
        },
      );
    }
  }

  for (final pending in [false, true]) {
    testWidgets('keyed source survives 20 rebuilds, pending $pending', (
      t,
    ) async {
      final phase = ValueNotifier(0);
      addTearDown(phase.dispose);
      final old = Completer<Iterable<String>>();
      final next = Completer<Iterable<String>>();
      final calls = <int>[];
      await t.pumpWidget(
        ShadcnApp(
          home: ValueListenableBuilder<int>(
            valueListenable: phase,
            builder: (_, n, _) => Column(
              children: [
                Text('frame $n'),
                TextField(
                  features: [
                    InputAutoCompleteFeature.withSource(
                      sourceKey: n < 21
                          ? 'first'
                          : n == 21
                          ? 'second'
                          : null,
                      child: const SizedBox(),
                      querySuggestions: (s) {
                        calls.add(n);
                        if (n < 21) return pending ? old.future : ['apple'];
                        if (n == 21) return next.future;
                        return ['grape'];
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byType(EditableText).first, 'a');
      await t.pumpAndSettle();
      for (var i = 1; i <= 20; i++) {
        phase.value = i;
        await t.pumpAndSettle();
      }
      expect(calls, [0]);
      if (pending) {
        old.complete(['apple']);
        await t.pumpAndSettle();
      }
      expect(find.text('apple'), findsOneWidget);
      for (final i in [21, 22]) {
        phase.value = i;
        await t.pumpAndSettle();
      }
      next.complete(['obsolete']);
      await t.pumpAndSettle();
      expect(calls, [0, 21, 22]);
      expect(find.text('grape'), findsOneWidget);
      expect(find.text('obsolete'), findsNothing);
    });
  }

  for (final mode in [
    'switch',
    'pending',
    'replacement pending',
    'newest',
    'same results',
    'read only',
    'read only pending',
    'clear before frame',
    'edit before frame',
    'compose before frame',
    'dismissed',
    'idle',
    'stable source',
  ]) {
    testWidgets('suggestion source $mode', (t) async {
      final focus = FocusNode(),
          next = FocusNode(),
          text = TextEditingController(),
          phase = ValueNotifier(0);
      final old = Completer<Iterable<String>>(),
          fresh = Completer<Iterable<String>>();
      for (final c in [focus, next, text, phase]) {
        addTearDown(c.dispose);
      }
      final queries = <int>[];
      FutureOr<Iterable<String>> initial(String s) {
        queries.add(0);
        return ['pending', 'newest', 'read only pending'].contains(mode)
            ? old.future
            : ['apple', 'apricot'];
      }

      await t.pumpWidget(
        ShadcnApp(
          home: Column(
            children: [
              ValueListenableBuilder<int>(
                valueListenable: phase,
                builder: (_, n, _) => SizedBox(
                  width: 300,
                  child: TextField(
                    controller: text,
                    focusNode: focus,
                    readOnly: n > 0 && mode.startsWith('read only'),
                    features: [
                      InputFeature.autoComplete(
                        mode: AutoCompleteMode.replaceAll,
                        child: const SizedBox(),
                        querySuggestions: n == 0 || mode == 'stable source'
                            ? initial
                            : (s) {
                                queries.add(n);
                                if (mode == 'same results') {
                                  return ['apple', 'apricot'];
                                }
                                if (mode == 'replacement pending' ||
                                    mode == 'newest' && n == 1) {
                                  return fresh.future;
                                }
                                return [n == 1 ? 'orange' : 'grape'];
                              },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 200),
              TextField(focusNode: next),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tab() async {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
      }

      if (mode != 'idle') {
        await t.enterText(find.byType(EditableText).first, 'a');
        await t.pumpAndSettle();
      }
      if (mode == 'dismissed') {
        await t.sendKeyEvent(LogicalKeyboardKey.escape);
        await t.pumpAndSettle();
      }
      if (mode == 'same results' || mode == 'stable source') {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      switch (mode) {
        case 'clear before frame':
          text.clear();
        case 'edit before frame':
          text.text = 'b';
        case 'compose before frame':
          text.value = text.value.copyWith(
            composing: const TextRange(start: 0, end: 1),
          );
        default:
          phase.value = 1;
          await t.pumpAndSettle();
          if (mode == 'newest') {
            phase.value = 2;
            await t.pumpAndSettle();
            fresh.complete(['banana']);
          }
          if (['pending', 'newest', 'read only pending'].contains(mode)) {
            old.complete(['apple']);
          }
          await t.pumpAndSettle();
      }
      if (mode == 'idle' || mode == 'dismissed') {
        expect(queries, mode == 'idle' ? isEmpty : [0]);
        expect(find.text('orange'), findsNothing);
        return;
      }
      if (['switch', 'pending', 'newest'].contains(mode)) {
        final value = mode == 'newest' ? 'grape' : 'orange';
        expect(find.text('apple'), findsNothing);
        expect(find.text(value), findsOneWidget);
        await tab();
        expect(text.text, value);
      } else if (mode == 'stable source' || mode == 'same results') {
        if (mode == 'stable source') expect(queries, [0]);
        await tab();
        expect(text.text, 'apricot');
      } else {
        if (!mode.endsWith('before frame')) {
          expect(find.text('apple'), findsNothing);
        }
        final before = text.text;
        await tab();
        expect(text.text, before);
        expect(next.hasFocus, isTrue);
        if (mode == 'replacement pending') {
          fresh.complete(['orange']);
          await t.pumpAndSettle();
          expect(find.text('orange'), findsNothing);
        }
      }
      expect(t.takeException(), isNull);
    });
  }
}
