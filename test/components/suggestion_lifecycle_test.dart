import 'dart:async';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final mode in [
    'clear',
    'programmatic',
    'swap',
    'sameTextSwap',
    'internal',
    'pendingSwap',
    'roundTrip',
    'rebuild',
    'ime',
    'imeDuringQuery',
    'imeCommit',
    'imeBlur',
    'imeText',
    'selection',
    'standalone',
  ]) {
    testWidgets('suggestion lifetime $mode', (t) async {
      final focus = FocusNode(),
          next = FocusNode(),
          text = TextEditingController(),
          other = TextEditingController(
            text: mode == 'sameTextSwap' ? 'a' : 'different',
          ),
          phase = ValueNotifier(0);
      final pending = Completer<Iterable<String>>();
      for (final c in [focus, next, text, other, phase]) {
        addTearDown(c.dispose);
      }
      final queries = <String>[];
      await t.pumpWidget(
        ShadcnApp(
          home: Column(
            children: [
              ValueListenableBuilder<int>(
                valueListenable: phase,
                builder: (_, n, _) {
                  final field = TextField(
                    controller: n == 1
                        ? other
                        : n == 2
                        ? null
                        : text,
                    focusNode: focus,
                    features: [
                      if (mode != 'standalone')
                        InputFeature.autoComplete(
                          mode: AutoCompleteMode.replaceAll,
                          child: const SizedBox(),
                          querySuggestions: (s) {
                            queries.add(s);
                            if (s == 'a') return ['apple', 'apricot'];
                            return pending.future;
                          },
                        ),
                    ],
                  );
                  return SizedBox(
                    width: 300,
                    child: mode == 'standalone'
                        ? AutoComplete(
                            mode: AutoCompleteMode.replaceAll,
                            suggestions: const ['apple'],
                            child: field,
                          )
                        : field,
                  );
                },
              ),
              const SizedBox(height: 190),
              TextField(focusNode: next),
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      final editor = find.byType(EditableText).first;
      Future<void> tab() async {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pumpAndSettle();
      }

      await t.enterText(editor, 'a');
      await t.pumpAndSettle();
      expect(find.text('apple'), findsOneWidget);
      if (mode == 'pendingSwap' || mode == 'imeDuringQuery') {
        await t.enterText(editor, 'b');
        await t.pumpAndSettle();
      }
      switch (mode) {
        case 'programmatic':
          text.text = 'zz';
        case 'clear':
          text.clear();
        case 'swap' || 'sameTextSwap' || 'pendingSwap':
          phase.value = 1;
        case 'internal':
          phase.value = 2;
        case 'roundTrip':
          text.text = 'b';
          text.text = 'a';
        case 'selection':
          text.selection = const TextSelection.collapsed(offset: 0);
        case 'rebuild':
          await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          phase.value = 3;
        case 'imeText':
          t.testTextInput.updateEditingValue(
            const TextEditingValue(
              text: 'ab',
              selection: TextSelection.collapsed(offset: 2),
              composing: TextRange(start: 0, end: 2),
            ),
          );
        case 'ime' ||
            'imeDuringQuery' ||
            'imeCommit' ||
            'imeBlur' ||
            'standalone':
          t.testTextInput.updateEditingValue(
            text.value.copyWith(composing: const TextRange(start: 0, end: 1)),
          );
      }
      await t.pumpAndSettle();
      if (mode == 'pendingSwap' || mode == 'imeDuringQuery') {
        pending.complete(['banana']);
        await t.pumpAndSettle();
        expect(find.text('banana'), findsNothing);
      }
      if (mode == 'imeBlur') {
        next.requestFocus();
        await t.pumpAndSettle();
        text.clearComposing();
        await t.pumpAndSettle();
        focus.requestFocus();
        await t.pumpAndSettle();
        expect(queries, ['a']);
      }
      if (mode == 'imeText') {
        expect(queries, ['a']);
        t.testTextInput.updateEditingValue(
          const TextEditingValue(
            text: 'abc',
            selection: TextSelection.collapsed(offset: 3),
          ),
        );
        await t.pumpAndSettle();
        expect(queries, ['a', 'abc']);
        pending.complete(['abcde']);
        await t.pumpAndSettle();
        expect(find.text('abcde'), findsOneWidget);
        await tab();
        expect(text.text, 'abcde');
        return;
      }
      if (mode == 'imeCommit') {
        expect(find.text('apple'), findsNothing);
        t.testTextInput.updateEditingValue(
          text.value.copyWith(composing: TextRange.empty),
        );
        await t.pumpAndSettle();
      }
      if (mode == 'imeCommit') expect(queries, ['a', 'a']);
      if (['rebuild', 'selection', 'imeCommit'].contains(mode)) {
        await tab();
        expect(text.text, mode == 'rebuild' ? 'apricot' : 'apple');
      } else if (mode == 'standalone') {
        await tab();
        expect(text.text, 'a');
        return;
      } else {
        expect(find.text('apple'), findsNothing);
        final before = t.widget<EditableText>(editor).controller.text;
        await tab();
        expect(t.widget<EditableText>(editor).controller.text, before);
        expect(next.hasFocus, isTrue);
        return;
      }
      await tab();
      expect(next.hasFocus, isTrue);
      expect(t.takeException(), isNull);
    });
  }
}
