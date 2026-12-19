import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  test('原色在复制、序列化与重新指定主色时保持一致', () {
    const seed = Color(0xff0891b2);
    final c = ColorSchemes.lightZinc.withBrand(seed);
    expect(c.brand, seed);
    expect(c.primary, isNot(seed));
    expect(c.primaryForeground, Colors.white);
    expect(c.copyWith().brand, seed);
    expect(c.copyWith(primary: () => Colors.black).brand, Colors.black);
    expect(
        ColorScheme.fromColors(colors: c.toColorMap(), brightness: c.brightness)
            .brand,
        seed);
    expect(ColorScheme.fromMap(c.toMap()).brand, seed);
    expect(ColorScheme.lerp(c, c, .5).brand, seed);
    expect(c.primaryPressed.computeLuminance(),
        lessThan(c.primaryHover.computeLuminance()));
    expect(c.primaryHover.computeLuminance(),
        lessThan(c.primary.computeLuminance()));
  });

  test('交互态、弱强调及危险操作符合明暗背景对比度', () {
    for (final base in [ColorSchemes.lightZinc, ColorSchemes.darkZinc]) {
      for (final r in [0, 64, 128, 192, 255]) {
        for (final g in [0, 64, 128, 192, 255]) {
          for (final b in [0, 64, 128, 192, 255]) {
            final c = base.withBrand(Color.fromARGB(255, r, g, b));
            expect(colorContrast(c.primarySubtle, c.primarySubtleForeground),
                greaterThanOrEqualTo(4.5));
            for (final pair in [
              (c.primary, c.primaryForeground),
              (c.primaryHover, c.primaryForeground),
              (c.primaryPressed, c.primaryForeground),
              (c.danger.fill, c.danger.foreground),
              (c.danger.hover, c.danger.foreground),
              (c.danger.pressed, c.danger.foreground),
            ]) {
              expect(pair.$1.a, 1);
              expect(
                  colorContrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5));
              for (final bg in [c.background, c.card, c.popover, c.secondary]) {
                expect(colorContrast(pair.$1, bg), greaterThanOrEqualTo(3));
                expect(colorContrast(c.primaryText, bg),
                    greaterThanOrEqualTo(4.5));
              }
            }
          }
        }
      }
    }
  });

  testWidgets('四种风格的主按钮和危险按钮使用同一套实色状态', (tester) async {
    for (final style in ShadcnStyle.values) {
      for (final base in [ColorSchemes.lightZinc, ColorSchemes.darkZinc]) {
        final c = base.withBrand(const Color(0xff0891b2));
        await tester.pumpWidget(ShadcnApp(
            theme: ThemeData(style: style, colorScheme: c),
            home: Center(
                child: Row(children: [
              PrimaryButton(onPressed: () {}, child: const Text('Aa')),
              DestructiveButton(onPressed: () {}, child: const Text('Delete')),
            ]))));
        await tester.pumpAndSettle();
        for (final danger in [false, true]) {
          final button = find.byType(Button).at(danger ? 1 : 0);
          final context = tester.element(button);
          final variant = tester.widget<Button>(button).style;
          for (final (states, fill) in [
            (<WidgetState>{}, danger ? c.danger.fill : c.primary),
            ({WidgetState.hovered}, danger ? c.danger.hover : c.primaryHover),
            (
              {WidgetState.hovered, WidgetState.pressed},
              danger ? c.danger.pressed : c.primaryPressed
            ),
            ({WidgetState.disabled}, c.muted),
          ]) {
            final ink = states.contains(WidgetState.disabled)
                ? c.mutedForeground
                : danger
                    ? c.danger.foreground
                    : c.primaryForeground;
            expect((variant.decoration(context, states) as BoxDecoration).color,
                fill);
            expect(variant.textStyle(context, states).color, ink);
            expect(variant.iconTheme(context, states).color, ink);
          }
        }
      }
    }
  });
  testWidgets('青蓝、亮黄和蓝色在明暗模式下的交互色阶', (tester) async {
    const key = ValueKey('control-colors');
    await tester.pumpWidget(
      Center(
          child: RepaintBoundary(
              key: key,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final base in [
                  ColorSchemes.lightZinc,
                  ColorSchemes.darkZinc
                ])
                  for (final seed in const [
                    Color(0xff0891b2),
                    Color(0xffeab308),
                    Color(0xff2563eb)
                  ])
                    _strip(base.withBrand(seed)),
              ]))),
    );
    await expectLater(
        find.byKey(key), matchesGoldenFile('goldens/control_colors.png'));
  });
}

Widget _strip(ColorScheme c) => ColoredBox(
    color: c.card,
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Row(
          textDirection: TextDirection.ltr,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (fill, ink) in [
              (c.brand, foregroundOn(c.brand)),
              (c.primary, c.primaryForeground),
              (c.primaryHover, c.primaryForeground),
              (c.primaryPressed, c.primaryForeground),
              (c.primarySubtle, c.primarySubtleForeground),
              (c.danger.fill, c.danger.foreground),
            ])
              Padding(
                  padding: const EdgeInsets.all(4),
                  child: ColoredBox(
                      color: fill,
                      child: SizedBox(
                          width: 64,
                          height: 40,
                          child: Center(
                              child: ColoredBox(
                                  color: ink,
                                  child:
                                      const SizedBox(width: 24, height: 4)))))),
          ]),
    ));
