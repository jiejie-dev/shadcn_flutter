import 'package:docs/pages/docs/style_matrix.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  testWidgets('双端五风格同屏，密度仅影响 Felorx，窗口大小不影响设备模拟', (tester) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.binding.setSurfaceSize(const Size(1620, 1400));
    await tester.pumpWidget(const ShadcnApp(
        scaling: AdaptiveScaling.desktop,
        home: Scaffold(child: SingleChildScrollView(child: StyleMatrix()))));
    await tester.pumpAndSettle();
    Finder inCell(String key, Type type) => find.descendant(
        of: find.byKey(ValueKey(key)), matching: find.byType(type));
    double height(String key) =>
        tester.getSize(inCell(key, PrimaryButton)).height;
    for (final style in ShadcnStyle.values) {
      for (final device in ['desktop', 'mobile']) {
        final field = inCell('${style.name}-$device', TextField);
        expect(Theme.of(tester.element(field)).style, style);
      }
    }
    expect(height('felorx-desktop'), 34);
    expect(height('felorx-mobile'), 44);
    final nova = height('nova-mobile');
    for (final pair in {'舒适': 44.0, '标准': 37.0, '紧凑': 34.0}.entries) {
      await tester.tap(find.text(pair.key).first);
      await tester.pumpAndSettle();
      expect(height('felorx-desktop'), pair.value);
      expect(height('felorx-mobile'), pair.value);
      expect(height('nova-mobile'), nova);
    }
    await tester.tap(find.text('自动').first);
    await tester.pumpAndSettle();
    await tester.tap(inCell('felorx-mobile', PrimaryButton));
    await tester.pumpAndSettle();
    expect(find.text('已保存'), findsNWidgets(2));
    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(
        Theme.of(tester.element(inCell('maia-desktop', TextField))).brightness,
        Brightness.dark);
    await tester.binding.setSurfaceSize(const Size(360, 900));
    await tester.pumpAndSettle();
    expect(height('felorx-desktop'), 34);
    expect(height('felorx-mobile'), 44);
    await tester.tap(find.text('总览'));
    await tester.pumpAndSettle();
    expect(find.text('已保存'), findsNWidgets(2));
    expect(tester.getTopRight(inCell('vega-desktop', TextField)).dx,
        lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
  });
}
