import 'dart:async';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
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
