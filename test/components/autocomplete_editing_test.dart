import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LogicalKeyboardKey, MaxLengthEnforcement;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final tap in [false, true]) {
    for (final kind in [
      'readOnly',
      'filter',
      'limit',
      'full',
      'append',
      'selection',
      'reverse',
      'word',
      'all',
      'unchanged',
      'escape',
      'back',
    ]) {
      testWidgets('autocomplete edit $kind tap=$tap', (t) async {
        final field = FocusNode(), next = FocusNode(), prev = FocusNode();
        final initial = kind == 'limit'
            ? '1'
            : kind == 'full' || kind == 'filter'
            ? '12'
            : '12 45';
        final text = TextEditingController(text: initial);
        final changes = <String>[];
        addTearDown(field.dispose);
        addTearDown(next.dispose);
        addTearDown(prev.dispose);
        addTearDown(text.dispose);
        final suggestion = kind == 'filter'
            ? 'a34b'
            : kind == 'unchanged'
            ? initial
            : 'abc';
        await t.pumpWidget(
          ShadcnApp(
            home: Center(
              child: SizedBox(
                width: 300,
                child: Column(
                  children: [
                    TextField(focusNode: prev),
                    AutoComplete(
                      suggestions: [suggestion, 'xyz'],
                      mode: switch (kind) {
                        'append' => AutoCompleteMode.append,
                        'selection' ||
                        'reverse' ||
                        'word' => AutoCompleteMode.replaceWord,
                        _ => AutoCompleteMode.replaceAll,
                      },
                      child: TextField(
                        controller: text,
                        focusNode: field,
                        readOnly: kind == 'readOnly',
                        onChanged: changes.add,
                        inputFormatters: kind == 'filter'
                            ? [FilteringTextInputFormatter.digitsOnly]
                            : null,
                        maxLengthEnforcement: MaxLengthEnforcement.enforced,
                        maxLength: kind == 'limit' || kind == 'full' ? 2 : null,
                      ),
                    ),
                    TextField(focusNode: next),
                  ],
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        field.requestFocus();
        await t.pumpAndSettle();
        text.selection = switch (kind) {
          'selection' => const TextSelection(baseOffset: 1, extentOffset: 4),
          'reverse' => const TextSelection(baseOffset: 4, extentOffset: 1),
          _ => TextSelection.collapsed(offset: kind == 'limit' ? 1 : 2),
        };
        await t.pumpAndSettle();
        if (kind == 'escape') {
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
        } else if (tap) {
          await t.tap(find.text(suggestion).last);
        } else {
          await t.sendKeyEvent(LogicalKeyboardKey.tab);
        }
        await t.pumpAndSettle();
        final expected = switch (kind) {
          'escape' || 'unchanged' || 'readOnly' || 'full' => initial,
          'filter' => '34',
          'limit' => 'ab',
          'append' => '12abc 45',
          'selection' || 'reverse' => '1abc5',
          'word' => 'abc 45',
          _ => 'abc',
        };
        expect(find.text('xyz'), findsNothing);
        expect(text.text, expected);
        expect(changes, [if (expected != initial) expected]);
        if (kind == 'append') expect(text.selection.extentOffset, 5);
        if (kind == 'selection' || kind == 'reverse') {
          expect(text.selection.extentOffset, 4);
        }
        if (kind == 'back') {
          await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        }
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        if (kind == 'back') {
          await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        }
        await t.pumpAndSettle();
        expect((kind == 'back' ? prev : next).hasFocus, isTrue);
        expect(t.takeException(), isNull);
      });
    }
  }
}
