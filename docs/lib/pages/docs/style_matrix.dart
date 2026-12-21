import 'package:docs/pages/docs_page.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

class StyleMatrixPage extends StatelessWidget {
  const StyleMatrixPage({super.key});
  @override
  Widget build(BuildContext context) => const DocsPage(
        name: 'style-matrix',
        child: StyleMatrix(),
      );
}

const _densityNames = {
  ComponentDensity.automatic: '自动',
  ComponentDensity.compact: '紧凑',
  ComponentDensity.standard: '标准',
  ComponentDensity.comfortable: '舒适',
};

/// Two independent device scopes render the same form and palette.
class StyleMatrix extends StatefulWidget {
  const StyleMatrix({super.key});
  @override
  State<StyleMatrix> createState() => _StyleMatrixState();
}

class _StyleMatrixState extends State<StyleMatrix> {
  ComponentDensity density = ComponentDensity.automatic;
  bool? dark;
  bool? originalSize;
  bool brand = true;
  final _boardKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, bounds) {
      final narrow = bounds.maxWidth < 720;
      return _preview(context, narrow);
    });
  }

  Widget _preview(BuildContext context, bool narrow) {
    final isDark = dark ?? Theme.of(context).brightness == Brightness.dark;
    final zoom = originalSize ?? narrow;
    final zinc = isDark ? ColorSchemes.darkZinc : ColorSchemes.lightZinc;
    final palette = brand ? zinc.withBrand(const Color(0xff0f766e)) : zinc;
    Widget choice(String label, bool active, VoidCallback onTap) => Semantics(
        selected: active,
        child: active
            ? PrimaryButton(onPressed: onTap, child: Text(label))
            : OutlineButton(onPressed: onTap, child: Text(label)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (narrow)
        const Text('桌面与移动风格对比').h3()
      else
        const Text('桌面与移动风格对比').h1(),
      Text(narrow && zoom
              ? '横向滑动查看五种风格，或切到总览。密度仅调整 Felorx。'
              : '每列展示同一种风格。上排模拟桌面鼠标，下排模拟手机触控。密度仅调整 Felorx。')
          .muted(),
      Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Felorx 密度').small().medium(),
            for (final entry in _densityNames.entries)
              choice(entry.value, density == entry.key,
                  () => setState(() => density = entry.key)),
            choice('品牌色', brand, () => setState(() => brand = !brand)),
            choice('深色', isDark, () => setState(() => dark = !isDark)),
            choice(narrow ? '总览' : '原始大小', narrow ? !zoom : zoom,
                () => setState(() => originalSize = !zoom)),
          ]),
      _viewport(zoom, palette),
      const Text('点击日期、编辑任务或切换提醒。预览设置不会改变文档主题。').small().muted(),
    ]).gap(16);
  }

  Widget _viewport(bool zoom, ColorScheme palette) {
    final board = RepaintBoundary(
        key: const ValueKey('board'),
        child: _Board(key: _boardKey, colors: palette, density: density));
    if (zoom) {
      return SingleChildScrollView(
          scrollDirection: Axis.horizontal, child: board);
    }
    return FittedBox(
        fit: BoxFit.scaleDown, alignment: Alignment.topLeft, child: board);
  }
}

class _Board extends StatelessWidget {
  final ColorScheme colors;
  final ComponentDensity density;
  const _Board({super.key, required this.colors, required this.density});
  @override
  Widget build(BuildContext context) {
    final styles = [
      ShadcnStyle.felorx,
      ...ShadcnStyle.values.where((s) => s != ShadcnStyle.felorx)
    ];
    return Container(
      key: const ValueKey('matrix'),
      width:
          1512 * MediaQuery.textScalerOf(context).scale(16).clamp(16, 48) / 16,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: Color.alphaBlend(
              colors.muted.withValues(alpha: .6), colors.background),
          borderRadius: BorderRadius.circular(16)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: colors.foreground, fontSize: 16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            for (final style in styles)
              Expanded(
                  child: Row(children: [
                Text(style.label).large().semiBold(),
                if (style == ShadcnStyle.felorx) ...[
                  const Gap(10),
                  Text(_densityNames[density]!,
                      style: TextStyle(
                          color: colors.mutedForeground, fontSize: 14)),
                ],
              ]))
          ]).gap(16),
          for (final mobile in [false, true]) ...[
            const Gap(20),
            Row(children: [
              Icon(mobile ? LucideIcons.smartphone : LucideIcons.monitor,
                  size: 18, color: colors.mutedForeground),
              const Gap(8),
              Text(mobile ? '移动端' : '桌面端').medium(),
              const Gap(14),
              Expanded(child: Container(height: 1, color: colors.border)),
            ]),
            const Gap(14),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final style in styles)
                Expanded(
                    child: _Device(
                  key: ValueKey(
                      '${style.name}-${mobile ? "mobile" : "desktop"}'),
                  style: style,
                  colors: colors,
                  mobile: mobile,
                  density: density,
                )),
            ]).gap(16),
          ],
        ]),
      ),
    );
  }
}

class _Device extends StatelessWidget {
  final ShadcnStyle style;
  final ColorScheme colors;
  final bool mobile;
  final ComponentDensity density;
  const _Device(
      {super.key,
      required this.style,
      required this.colors,
      required this.mobile,
      required this.density});
  @override
  Widget build(BuildContext context) {
    final platform = mobile ? TargetPlatform.iOS : TargetPlatform.macOS;
    final base = ThemeData(
        style: style,
        platform: platform,
        colorScheme: colors,
        density: style == ShadcnStyle.felorx
            ? density.resolve(platform: platform)
            : null);
    final theme = AdaptiveScaler.defaultScaling(base).scale(base);
    return Theme(
        data: theme,
        child: DefaultTextStyle.merge(
          style: theme.typography.small.copyWith(color: colors.foreground),
          child: IconTheme.merge(
              data: theme.iconTheme.small.copyWith(color: colors.foreground),
              child: const _Task()),
        ));
  }
}

class _Task extends StatefulWidget {
  const _Task();
  @override
  State<_Task> createState() => _TaskState();
}

class _TaskState extends State<_Task> {
  bool reminder = true;
  int day = 0;
  bool saved = false;
  final title = TextEditingController(text: '整理产品周报');
  static const dates = ['今天', '明天', '下周一'];
  @override
  void dispose() {
    title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gap = theme.density.baseGap * theme.scaling;
    final palette = theme.colorScheme;
    return Card(
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
          Row(children: [
            Expanded(child: const Text('编辑任务').base().semiBold()),
            SecondaryBadge(child: Text(saved ? '已保存' : '进行中')),
          ]),
          TextField(
              controller: title,
              onChanged: (_) => setState(() => saved = false)),
          Select<int>(
              value: day,
              itemBuilder: (_, i) => Label(
                  leading: const Icon(LucideIcons.calendarDays),
                  child: Text(dates[i])),
              onChanged: (v) => setState(() {
                    day = v ?? day;
                    saved = false;
                  }),
              popup: SelectPopup.noVirtualization(
                  items: SelectItemList(children: [
                for (int i = 0; i < dates.length; i++)
                  SelectItemButton(value: i, child: Text(dates[i])),
              ])).call),
          Row(children: [
            const Expanded(child: Text('到期提醒')),
            Switch(
                value: reminder,
                onChanged: (v) => setState(() {
                      reminder = v;
                      saved = false;
                    })),
          ]),
          Container(height: 1, color: palette.border),
          Row(children: [
            Expanded(
                child: OutlineButton(
                    onPressed: () => setState(() {
                          title.text = '整理产品周报';
                          day = 0;
                          reminder = true;
                          saved = false;
                        }),
                    child: const Text('重置'))),
            Expanded(
                child: PrimaryButton(
                    onPressed: () => setState(() => saved = true),
                    child: Text(saved ? '已保存' : '保存'))),
          ]).gap(gap),
        ]).gap(gap * 1.5));
  }
}
