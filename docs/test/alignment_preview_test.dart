import 'package:docs/pages/docs/alignment_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final width in [320.0, 1100.0]) {
    testWidgets('文字对齐预览切换语言、方向、字号和辅助线 $width', (tester) async {
      tester.view.physicalSize = Size(width, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ShadcnApp(
          home: Scaffold(
              child: SingleChildScrollView(child: AlignmentPreview()))));
      await tester.pumpAndSettle();
      expect(find.byType(EditableText), findsNWidgets(2 * ShadcnStyle.values.length));
      Future<void> choose(String text) async {
        await tester.tap(find.text(text).first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await choose('Maia');
      expect(find.byType(EditableText), findsNWidgets(2));
      await choose('文字边界');
      await choose('阿拉伯语');
      expect(Directionality.of(tester.element(find.byType(EditableText).first)),
          TextDirection.rtl);
      await choose('自然');
      await choose('200%');
      await choose('深色');
      await choose('错误边框');
      await choose('前后缀图标');
      await choose('中心线');
      await choose('禁用表单');
      expect(tester.widget<TextField>(find.byType(TextField).first).enabled,
          isFalse);
    });
  }
}
