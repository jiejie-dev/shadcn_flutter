import 'package:docs/main.dart' as docs;
import 'package:docs/pages/docs/style_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('文档风格切换保留各自的密度和圆角', (tester) async {
    await tester.runAsync(docs.loadDocsMetadata);
    SharedPreferences.setMockInitialValues({'radius': .75});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 960);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const docs.MyApp(
      initialColorScheme: ColorSchemes.lightZinc,
      initialRadius: .75,
      initialDensity: Density.defaultDensity,
      initialScaling: 1,
      initialSurfaceOpacity: 1,
      initialSurfaceBlur: 0,
      initialPath: '/styles',
    ));
    await tester.pumpAndSettle();
    final app = tester.state<docs.MyAppState>(find.byType(docs.MyApp));
    final prefs = await SharedPreferences.getInstance();
    await tester.tap(find.text('Nova').first);
    await tester.pumpAndSettle();
    expect(app.style, ShadcnStyle.nova);
    expect(app.density, Density.reducedDensity);
    expect(prefs.getString('componentStyle'), 'nova');
    app.changeDensity(Density.compactDensity);
    await tester.pumpAndSettle();
    await app.changeStyle(ShadcnStyle.newYork);
    await tester.pumpAndSettle();
    expect(app.radius, .75);
    expect(app.density, Density.defaultDensity);
    await app.changeStyle(ShadcnStyle.nova);
    await tester.pumpAndSettle();
    expect(app.density, Density.compactDensity);
    expect(find.byType(TextField), findsAtLeastNWidgets(4));
    await tester.tap(find.text('当前风格'));
    await tester.pumpAndSettle();
    expect(find.byType(StyleComparison), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(StyleComparison), matching: find.byType(TextField)),
        findsOneWidget);
  });

  testWidgets('五种风格在 320 宽和双倍字号下均能弹出并关闭确认框', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1340, 1500);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const ShadcnApp(
      scaling: AdaptiveScaling.desktop,
      home: Scaffold(
          child: SingleChildScrollView(
        child: StyleComparison(
            styles: ShadcnStyle.values,
            palette: ColorSchemes.darkZinc,
            width: 320,
            textScale: 2),
      )),
    ));
    await tester.pumpAndSettle();
    for (final style in ShadcnStyle.values) {
      final save = find.descendant(
          of: find.byKey(ValueKey(style)), matching: find.text('保存'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();
      final dialog = find.byType(AlertDialog);
      expect(Theme.of(tester.element(dialog)).style, style);
      expect(tester.getSize(dialog).width, lessThanOrEqualTo(320));
      await tester.tap(find.text('保存并退出'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
    }
  });
}
