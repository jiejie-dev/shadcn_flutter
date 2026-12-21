import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import 'test_helper.dart';

void main() {
  test('风格默认值、显式覆盖和动画插值互相独立', () {
    const original = ThemeData();
    expect(original.style, ShadcnStyle.newYork);
    expect(original.radius, .5);
    expect(original.density, Density.defaultDensity);
    final nova = original.copyWith(style: () => ShadcnStyle.nova);
    const maia = ThemeData.dark(style: ShadcnStyle.maia);
    expect(nova.density, Density.reducedDensity);
    expect(maia.density, Density.spaciousDensity);
    expect(nova.radiusMd, lessThan(original.radiusMd));
    expect(maia.radiusMd, greaterThan(original.radiusMd));
    final custom = nova.copyWith(
      radius: () => .9,
      density: () => Density.compactDensity,
    );
    final vega = custom.copyWith(style: () => ShadcnStyle.vega);
    expect(vega.radius, .9);
    expect(vega.density, Density.compactDensity);
    expect(vega, isNot(custom));
    expect(ThemeData.lerp(nova, maia, 1), maia);
    expect(ThemeData.lerp(nova, maia, .25).radius, closeTo(.6125, .001));
  });

  testWidgets('主按钮悬停、按下和禁用状态可区分，禁用优先', (tester) async {
    await tester.pumpWidget(const SimpleApp(child: Text('button states')));
    final context = tester.element(find.text('button states'));
    Color fill(Set<WidgetState> states) =>
        (ButtonVariance.primary.decoration(context, states) as BoxDecoration)
            .color!;
    final normal = fill({});
    final hover = fill({WidgetState.hovered});
    final pressed = fill({WidgetState.pressed, WidgetState.hovered});
    final disabled = fill({WidgetState.disabled, WidgetState.hovered});
    expect({normal, hover, pressed}, hasLength(3));
    for (final color in [normal, hover, pressed]) {
      expect(color.a, 1);
      expect(colorContrast(color, Theme.of(context).colorScheme.primaryForeground),
          greaterThanOrEqualTo(4.5));
    }
    expect(disabled, Theme.of(context).colorScheme.muted);
  });

  testWidgets('分页按栏宽保留完整文字、图标或页数摘要', (tester) async {
    for (final width in [760.0, 390.0, 288.0]) {
      await tester.pumpWidget(
        SimpleApp(
          child: Center(
            child: SizedBox(
              width: width,
              child: Pagination(
                page: 1,
                totalPages: 20,
                maxPages: 3,
                onPageChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Next'), width == 760 ? findsOneWidget : findsNothing);
      expect(find.text('1 / 20'), width == 288 ? findsOneWidget : findsNothing);
      expect(find.byIcon(RadixIcons.chevronRight), findsOneWidget);
    }
  });

  for (final dark in [false, true]) {
    final palette = dark ? ColorSchemes.darkZinc : ColorSchemes.lightZinc;
    testWidgets('Zinc 错误提示文字与实际表面有足够对比度 dark=$dark', (tester) async {
      await tester.pumpWidget(
        SimpleApp(
          theme: ThemeData(colorScheme: palette),
          child: const Alert.destructive(
            title: Text('连接中断'),
            content: Text('请重试'),
          ),
        ),
      );
      final surface = tester
          .widget<OutlinedContainer>(find.byType(OutlinedContainer))
          .backgroundColor!;
      final bg = surface.computeLuminance() + .05;
      for (final text in ['连接中断', '请重试']) {
        final style = DefaultTextStyle.of(
          tester.element(find.text(text)),
        ).style;
        final ratio = (style.color!.computeLuminance() + .05) / bg;
        expect(ratio > 1 ? ratio : 1 / ratio, greaterThanOrEqualTo(4.5));
      }
    });

    testWidgets('五种风格的按钮、表单和卡片 dark=$dark', (tester) async {
      final fonts = FontLoader('packages/shadcn_flutter/GeistSans');
      for (final weight in ['Regular', 'Medium', 'SemiBold']) {
        fonts.addFont(
          rootBundle.load(
            'packages/shadcn_flutter/lib/fonts/Geist-$weight.otf',
          ),
        );
      }
      await fonts.load();
      await tester.binding.setSurfaceSize(const Size(1040, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const key = ValueKey('styles');
      await tester.pumpWidget(
        SimpleApp(
          theme: ThemeData(
            platform: TargetPlatform.macOS,
            colorScheme: palette,
          ),
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: palette.background,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final style in ShadcnStyle.values)
                      Theme(
                        data: ThemeData(
                          style: style,
                          platform: TargetPlatform.macOS,
                          colorScheme: palette,
                        ),
                        child: SizedBox(
                          width: 198,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Card(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(style.label).small().semiBold(),
                                  const TextField(placeholder: Text('Project')),
                                  PrimaryButton(
                                    onPressed: () {},
                                    child: const Text('Save'),
                                  ),
                                  const PrimaryButton(
                                    onPressed: null,
                                    child: Text('Archive'),
                                  ),
                                ],
                              ).gap(10),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('goldens/styles_${dark ? "dark" : "light"}.png'),
      );
    });
  }

  for (final style in ShadcnStyle.values) {
    testWidgets('${style.label} 放大后弹窗按钮完整、文字对齐且可滚动', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 480);
      addTearDown(tester.view.reset);
      var saved = false;
      final longText = '尚有未保存的修改。' * 30;
      await tester.pumpWidget(
        SimpleApp(
          theme: ThemeData(style: style, platform: TargetPlatform.android),
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: Center(
                child: AlertDialog(
                  title: const Text('编辑'),
                  content: Text(longText),
                  actions: [
                    OutlineButton(
                      onPressed: () {},
                      child: const Text('返回并继续编辑'),
                    ),
                    PrimaryButton(
                      onPressed: () => saved = true,
                      child: const Text('保存更改并退出'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('编辑')).dx,
        tester.getTopLeft(find.text(longText)).dx,
      );
      final save = find.byType(PrimaryButton);
      expect(tester.getRect(save).bottom, lessThanOrEqualTo(480));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(save);
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(320));
      expect(
        bounds.top,
        greaterThanOrEqualTo(tester.getRect(find.byType(OutlineButton)).bottom),
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved, isTrue);
    });

    testWidgets('${style.label} 窄栏操作换行、标签可选、分页可用', (tester) async {
      int selected = 0;
      int page = 1;
      await tester.pumpWidget(
        SimpleApp(
          theme: ThemeData(style: style),
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 288,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Alert(
                      title: const Text('更新'),
                      content: const Text('下次启动时将自动安装更新，请提前保存所有更改。'),
                      trailing: OutlineButton(
                        onPressed: () {},
                        child: const Text('查看详情'),
                      ),
                    ),
                    Tabs(
                      index: selected,
                      onChanged: (i) => selected = i,
                      children: const [
                        TabItem(child: Text('基本信息')),
                        TabItem(child: Text('通知设置')),
                        TabItem(child: Text('操作记录')),
                      ],
                    ),
                    Pagination(
                      page: page,
                      totalPages: 20,
                      maxPages: 3,
                      onPageChanged: (p) => page = p,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('查看详情')).dy,
        greaterThan(
          tester.getBottomLeft(find.text('下次启动时将自动安装更新，请提前保存所有更改。')).dy,
        ),
      );
      for (final label in ['操作记录', '1 / 20']) {
        expect(tester.getRect(find.text(label)).right, lessThanOrEqualTo(288));
      }
      await tester.ensureVisible(find.text('操作记录'));
      await tester.tap(find.text('操作记录'));
      expect(selected, 2);
      final next = find.byIcon(RadixIcons.chevronRight);
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(page, 2);
    });
  }
}
