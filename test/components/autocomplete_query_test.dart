import 'dart:async';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final mode in [
    'waiting',
    'dismiss',
    'latest',
    'error',
    'same',
    'controller',
    'accept',
    'tap',
    'sync',
    'dispose',
  ]) {
    testWidgets('input feature binds completions to the active query $mode', (
      t,
    ) async {
      final field = FocusNode(),
          next = FocusNode(),
          text = TextEditingController();
      final changes = <String>[], queries = <String>[];
      final pending = Completer<Iterable<String>>();
      addTearDown(field.dispose);
      addTearDown(next.dispose);
      addTearDown(text.dispose);
      await t.pumpWidget(
        ShadcnApp(
          home: Column(
            children: [
              SizedBox(
                width: 350,
                child: TextField(
                  focusNode: field,
                  controller: text,
                  onChanged: changes.add,
                  features: [
                    InputFeature.autoComplete(
                      child: const SizedBox(),
                      mode: AutoCompleteMode.replaceAll,
                      querySuggestions: (s) {
                        queries.add(s);
                        if (mode == 'sync') return ['${s}x'];
                        if (s == 'b') return pending.future;
                        return Future<Iterable<String>>.value([
                          s == 'a' ? 'apple' : '${s}x',
                        ]);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 250),
              TextField(focusNode: next),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> type(String s) async {
        await t.enterText(find.byType(EditableText).first, s);
        await t.pumpAndSettle();
      }

      Future<void> tab() async {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
      }

      await type('a');
      final first = mode == 'sync' ? 'ax' : 'apple';
      expect(find.text(first), findsOneWidget);
      if (['accept', 'tap', 'sync'].contains(mode)) {
        if (mode == 'tap') {
          await t.tap(find.text(first));
          await t.pumpAndSettle();
        } else {
          await tab();
        }
        expect(text.text, first);
        expect(changes, ['a', first]);
        expect(queries, ['a']);
        expect(find.byType(PopoverOverlayWidget), findsNothing);
        await tab();
        expect(next.hasFocus, isTrue);
      } else {
        await type('b');
        expect(find.text('apple'), findsNothing);
        if (mode == 'waiting') {
          await tab();
          expect(next.hasFocus, isTrue);
          expect(text.text, 'b');
        }
        if (mode == 'dismiss') await t.sendKeyEvent(LogicalKeyboardKey.escape);
        if (mode == 'latest') await type('c');
        if (mode == 'controller') text.text = 'changed';
        if (mode == 'dispose') await t.pumpWidget(const SizedBox());
        if (mode == 'error') {
          pending.completeError(Exception('offline'));
        } else {
          pending.complete([mode == 'same' ? 'apple' : 'banana']);
        }
        await t.pumpAndSettle();
        if (mode == 'same' || mode == 'latest') {
          final value = mode == 'same' ? 'apple' : 'cx';
          expect(find.text(value), findsOneWidget);
          await tab();
          expect(text.text, value);
        } else {
          expect(find.text('banana'), findsNothing);
        }
      }
      expect(t.takeException(), isNull);
    });
  }
}
