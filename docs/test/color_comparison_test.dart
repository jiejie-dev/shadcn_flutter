import 'package:docs/pages/docs/color_comparison.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final width in [320.0, 552.0, 960.0]) {
    testWidgets('品牌色对照、双模式交互和输入校验 $width', (tester) async {
      tester.view.physicalSize = Size(width, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ShadcnApp(
          home: Scaffold(
              child: SingleChildScrollView(child: ColorComparison()))));
      await tester.pumpAndSettle();
      expect(find.text('浅色模式'), findsOneWidget);
      expect(find.text('深色模式'), findsOneWidget);
      expect(find.text('#007C9A'), findsOneWidget);
      await tester.tap(find.text('保存更改').first);
      await tester.pumpAndSettle();
      expect(find.text('已保存'), findsOneWidget);
      final field = find.byType(EditableText);
      await tester.enterText(field, '#ff');
      await tester.pumpAndSettle();
      expect(find.textContaining('六位'), findsOneWidget);
      await tester.enterText(field, '#2563eb');
      await tester.pumpAndSettle();
      expect(find.textContaining('六位'), findsNothing);
      expect(find.text('#2563EB'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
