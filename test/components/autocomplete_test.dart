import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../test_helper.dart';

void main() {
  for (final tap in [false, true]) {
    testWidgets('accept initial suggestion tap=$tap', (t) async {
      final text = TextEditingController();
      final focus = FocusNode();
      addTearDown(text.dispose);
      addTearDown(focus.dispose);
      await t.pumpWidget(
        ShadcnApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: AutoComplete(
                suggestions: const ['apple', 'orange'],
                child: TextField(controller: text, focusNode: focus),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      focus.requestFocus();
      await t.pumpAndSettle();
      if (tap) {
        await t.tap(find.text('orange'));
      } else {
        await t.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await t.pump();
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      await t.pumpAndSettle();
      expect(text.text, 'orange');
      expect(find.text('apple'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
  for (final mode in ['initial', 'refocus', 'detach', 'clear', 'replace']) {
    testWidgets('autocomplete focus and popup lifetime $mode', (t) async {
      final phase = ValueNotifier(0);
      addTearDown(phase.dispose);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await t.pumpWidget(
        ShadcnApp(
          home: Center(
            child: SizedBox(
              width: 300,
              child: ValueListenableBuilder<int>(
                valueListenable: phase,
                builder: (_, s, ch) {
                  if (s == 2) return const Text('other');
                  return AutoComplete(
                    suggestions: s == 3
                        ? const ['new item']
                        : mode == 'initial' || s == 1
                        ? const ['first item']
                        : const [],
                    child: TextField(focusNode: focus),
                  );
                },
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('first item'), findsNothing);
      focus.requestFocus();
      await t.pumpAndSettle();
      if (mode != 'initial') {
        phase.value = 1;
        await t.pumpAndSettle();
      }
      expect(find.text('first item'), findsOneWidget);
      if (mode == 'refocus') {
        focus.unfocus();
        await t.pumpAndSettle();
        expect(find.text('first item'), findsNothing);
        focus.requestFocus();
        await t.pumpAndSettle();
        expect(find.text('first item'), findsOneWidget);
      }
      if (mode == 'replace') {
        phase.value = 3;
        await t.pumpAndSettle();
        expect(find.text('new item'), findsOneWidget);
      }
      phase.value = mode == 'clear' ? 0 : 2;
      await t.pumpAndSettle();
      expect(find.text('first item'), findsNothing);
      expect(find.text('new item'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
  group('AutoComplete', () {
    testWidgets('renders child widget', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: [],
            child: TextField(),
          ),
        ),
      );

      expect(find.byType(AutoComplete), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('shows suggestions when provided', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Apple', 'Banana', 'Cherry'],
            child: TextField(),
          ),
        ),
      );

      expect(find.byType(AutoComplete), findsOneWidget);
      // Suggestions should be available but not visible until triggered
    });

    testWidgets('handles empty suggestions list', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: [],
            child: TextField(),
          ),
        ),
      );

      expect(find.byType(AutoComplete), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('accepts custom popover constraints', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Test'],
            popoverConstraints: BoxConstraints(maxHeight: 200),
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(autoComplete.popoverConstraints, BoxConstraints(maxHeight: 200));
    });

    testWidgets('accepts custom popover width constraint', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Test'],
            popoverWidthConstraint: PopoverConstraint.anchorFixedSize,
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(autoComplete.popoverWidthConstraint,
          PopoverConstraint.anchorFixedSize);
    });

    testWidgets('accepts custom popover alignments', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Test'],
            popoverAnchorAlignment: AlignmentDirectional.topStart,
            popoverAlignment: AlignmentDirectional.bottomStart,
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(
          autoComplete.popoverAnchorAlignment, AlignmentDirectional.topStart);
      expect(autoComplete.popoverAlignment, AlignmentDirectional.bottomStart);
    });

    testWidgets('accepts custom mode', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Test'],
            mode: AutoCompleteMode.append,
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(autoComplete.mode, AutoCompleteMode.append);
    });

    testWidgets('accepts custom completer', (tester) async {
      String customCompleter(String suggestion) => '$suggestion!';

      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Test'],
            completer: customCompleter,
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(autoComplete.completer('Test'), 'Test!');
    });

    testWidgets('uses default completer when none provided', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Test'],
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(autoComplete.completer('Test'), 'Test');
    });

    testWidgets('works with TextField input', (tester) async {
      final controller = TextEditingController();

      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Apple', 'Banana'],
            child: TextField(
              controller: controller,
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextField), 'A');
      await tester.pump();

      expect(controller.text, 'A');
      expect(find.byType(AutoComplete), findsOneWidget);
    });

    testWidgets('handles large suggestions list', (tester) async {
      final suggestions = List.generate(100, (index) => 'Suggestion $index');

      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: suggestions,
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(autoComplete.suggestions.length, 100);
    });

    testWidgets('maintains child widget properties', (tester) async {
      const hintText = 'Enter text here';

      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: [],
            child: TextField(
              placeholder: Text(hintText),
            ),
          ),
        ),
      );

      expect(find.text(hintText), findsOneWidget);
    });

    testWidgets('handles null optional parameters', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          child: AutoComplete(
            suggestions: ['Test'],
            child: TextField(),
          ),
        ),
      );

      final autoComplete =
          tester.widget<AutoComplete>(find.byType(AutoComplete));
      expect(autoComplete.popoverConstraints, null);
      expect(autoComplete.popoverWidthConstraint, null);
      expect(autoComplete.popoverAnchorAlignment, null);
      expect(autoComplete.popoverAlignment, null);
      expect(autoComplete.mode, null);
    });

    testWidgets('renders in RTL', (tester) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: SimpleApp(
            child: AutoComplete(
              suggestions: ['Test'],
              child: TextField(),
            ),
          ),
        ),
      );

      expect(find.byType(AutoComplete), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });
  });
}
