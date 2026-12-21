import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../test_helper.dart';

void main() {
  for (final style in ShadcnStyle.values) {
    testWidgets('${style.label} 固定高度与自然高度的中英文按钮保留居中行框', (tester) async {
      final theme = ThemeData(style: style);
      await tester.pumpWidget(
        SimpleApp(
          theme: theme,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrimaryButton(onPressed: () {}, child: const Text('确定')),
                SizedBox(
                  height: 32,
                  child: OutlineButton(
                    onPressed: () {},
                    child: const Text('保存 AI'),
                  ),
                ),
                SizedBox(
                  height: 32,
                  child: SecondaryButton(
                    onPressed: () {},
                    leading: const Icon(Icons.add, size: 14),
                    child: const Text('Add'),
                  ),
                ),
                const SizedBox(
                  height: 32,
                  child: GhostButton(child: Text('取消')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final value in ['确定', '保存 AI', 'Add', '取消']) {
        final label = find.text(value);
        final button = find.ancestor(of: label, matching: find.byType(Button));
        final rect = tester.getRect(button);
        final effective = Theme.of(tester.element(label));
        final small = effective.typography.small;
        expect(
          rect.height,
          value == '确定'
              ? small.fontSize! * small.height! +
                    effective.density.baseGap * 2 * effective.scaling
              : 32,
        );
        expect(tester.getCenter(label).dy, closeTo(rect.center.dy, .01));
        final rich = tester.widget<RichText>(
          find.descendant(of: label, matching: find.byType(RichText)),
        );
        expect(rich.textHeightBehavior?.applyHeightToFirstAscent, isFalse);
        expect(rich.textHeightBehavior?.applyHeightToLastDescent, isFalse);
        expect(tester.getSize(label).height, greaterThanOrEqualTo(14));
      }
      expect(
        tester.getCenter(find.byIcon(Icons.add)).dy,
        tester.getCenter(find.text('Add')).dy,
      );
    });
  }

  testWidgets('按钮保留字号缩放、多行布局与显式行高行为', (tester) async {
    const behavior = TextHeightBehavior();
    await tester.pumpWidget(
      SimpleApp(
        child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrimaryButton(onPressed: () {}, child: const Text('两行\n文字')),
                PrimaryButton(
                  onPressed: () {},
                  child: const Text('Aa', textHeightBehavior: behavior),
                ),
                const Text('正文'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(find.text('两行\n文字')).height, greaterThan(42));
    final rich = tester.widget<RichText>(
      find.descendant(of: find.text('Aa'), matching: find.byType(RichText)),
    );
    expect(rich.textHeightBehavior, behavior);
    expect(
      tester.getSize(find.byType(PrimaryButton).last).height,
      greaterThanOrEqualTo(47),
    );
    expect(
      find.ancestor(of: find.text('正文'), matching: find.byType(PrimaryButton)),
      findsNothing,
    );
  });
}
