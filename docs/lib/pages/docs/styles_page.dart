import 'package:docs/main.dart';
import 'package:docs/pages/docs_page.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import 'style_preview.dart';

class StylesPage extends StatefulWidget {
  const StylesPage({super.key});

  @override
  State<StylesPage> createState() => _StylesPageState();
}

class _StylesPageState extends State<StylesPage> {
  bool compare = true;
  double scale = 1;
  double? width;
  Brightness? previewBrightness;

  @override
  Widget build(BuildContext context) {
    final MyAppState app = Data.of(context);
    final current = Theme.of(context);
    final dark = (previewBrightness ?? current.brightness) == Brightness.dark;
    final palette = previewBrightness == null
        ? current.colorScheme
        : dark
            ? ColorSchemes.darkZinc
            : ColorSchemes.lightZinc;
    Widget choice(String label, bool selected, VoidCallback select) =>
        Semantics(
            selected: selected,
            child: selected
                ? PrimaryButton(onPressed: select, child: Text(label))
                : OutlineButton(onPressed: select, child: Text(label)));
    return DocsPage(
      name: 'styles',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('组件风格').h1(),
          Wrap(spacing: 8, runSpacing: 8, children: [
            PrimaryButton(
                onPressed: () => context.goNamed('style-matrix'),
                child: const Text('桌面与移动风格对比')),
            OutlineButton(
                onPressed: () => context.goNamed('color-contrast'),
                child: const Text('对比交互色')),
            OutlineButton(
                onPressed: () => context.goNamed('alignment'),
                child: const Text('文字排版与对齐')),
          ]),

          const Text('选择风格会更新整个文档。每种风格分别保存圆角和密度设置。').muted(),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final style in ShadcnStyle.values)
              choice(style.label, app.style == style,
                  () => app.changeStyle(style)),
            OutlineButton(
                onPressed: () => context.goNamed('theme'),
                child: const Text('调整主题')),
          ]),
          SelectableText('ThemeData(style: ShadcnStyle.${app.style.name})')
              .mono()
              .small(),
          const Divider(),
          const Text('对比预览').large().semiBold(),
          Wrap(spacing: 8, runSpacing: 8, children: [
            choice('全部', compare, () => setState(() => compare = true)),
            choice('当前风格', !compare, () => setState(() => compare = false)),
            for (final item in const {
              null: '跟随主题',
              Brightness.light: '浅色 Zinc',
              Brightness.dark: '深色 Zinc'
            }.entries)
              choice(item.value, previewBrightness == item.key,
                  () => setState(() => previewBrightness = item.key)),
          ]),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final size in <double?>[null, 320, 390])
              choice(size == null ? '自适应' : '${size.toInt()} px', width == size,
                  () => setState(() => width = size)),
            for (final value in [1.0, 1.3, 2.0])
              choice('${(value * 100).round()}%', scale == value,
                  () => setState(() => scale = value)),
          ]),
          const Text('全部模式使用各风格的默认间距和圆角。当前风格可查看自定义设置。试试编辑表单、切换标签或打开弹窗。')
              .small()
              .muted(),
          StyleComparison(
            styles: compare ? ShadcnStyle.values : [app.style],
            palette: palette,
            width: width,
            textScale: scale,
            useOverrides: !compare,
          ),
        ],
      ).gap(16),
    );
  }
}
