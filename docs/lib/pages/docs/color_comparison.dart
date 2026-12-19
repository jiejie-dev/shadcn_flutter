import 'package:shadcn_flutter/shadcn_flutter.dart';

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
String _ratio(Color fill, Color ink) =>
    '${colorContrast(fill, ink).toStringAsFixed(2)}:1';

/// Compares the same source color on two independent, interactive surfaces.
class ColorComparison extends StatefulWidget {
  const ColorComparison({super.key});
  @override
  State<ColorComparison> createState() => _ColorComparisonState();
}

class _ColorComparisonState extends State<ColorComparison> {
  static const seeds = [
    0x0891b2,
    0x0f766e,
    0x16a34a,
    0x84cc16,
    0xeab308,
    0xea580c,
    0xef4444,
    0xdb2777,
    0x9333ea,
    0x526ed3,
    0x2563eb,
    0x18181b
  ];
  Color seed = const Color(0xff0891b2);
  final input = TextEditingController(text: '#0891B2');
  bool invalid = false;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outer = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 2,
          runSpacing: 8,
          children: [
            for (final value in seeds)
              _swatch(Color(0xff000000 | value), outer.colorScheme),
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                    width: 130,
                    child: TextField(
                        controller: input,
                        placeholder: const Text('#0891B2'),
                        onChanged: (value) {
                          final code =
                              value.trim().replaceFirst(RegExp('^#'), '');
                          final ok = RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(code);
                          setState(() {
                            invalid = !ok;
                            if (ok) {
                              seed = Color(
                                  0xff000000 | int.parse(code, radix: 16));
                            }
                          });
                        }))),
          ]),
      if (invalid) const Text('输入六位十六进制颜色，例如 #0891B2。').small(),
      LayoutBuilder(builder: (context, box) {
        final width =
            box.maxWidth >= 520 ? (box.maxWidth - 16) / 2 : box.maxWidth;
        return Wrap(spacing: 16, runSpacing: 16, children: [
          for (final dark in [false, true])
            SizedBox(width: width, child: _Panel(seed: seed, dark: dark)),
        ]);
      }),
      const Text('数值为文字与背景的对比度。普通文字目标为 4.5:1，图标与控件边界目标为 3:1。').small().muted(),
    ]).gap(18);
  }

  Widget _swatch(Color color, ColorScheme scheme) => Semantics(
      label: _hex(color),
      button: true,
      selected: seed == color,
      child: IconButton.ghost(
        onPressed: () => setState(() {
          seed = color;
          input.text = _hex(color);
          invalid = false;
        }),
        icon: Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: scheme.border)),
            child: seed == color
                ? Icon(Icons.check, size: 16, color: foregroundOn(color))
                : null),
      ));
}

class _Panel extends StatefulWidget {
  final Color seed;
  final bool dark;
  const _Panel({required this.seed, required this.dark});
  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> {
  bool checked = true, enabled = true, saved = false;
  @override
  void didUpdateWidget(_Panel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seed != widget.seed) saved = false;
  }

  @override
  Widget build(BuildContext context) {
    final colors =
        (widget.dark ? ColorSchemes.darkZinc : ColorSchemes.lightZinc)
            .withBrand(widget.seed);
    final theme = Theme.of(context).copyWith(colorScheme: () => colors);
    final original = foregroundOn(colors.brand);
    final ink = colors.primaryForeground;
    return Theme(
        data: theme,
        child: DefaultTextStyle.merge(
            style: theme.typography.small
                .copyWith(color: colors.foreground, height: 1.45),
            child: IconTheme.merge(
                data: IconThemeData(color: colors.foreground),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                      color: colors.card,
                      border: Border.all(color: colors.border),
                      borderRadius: BorderRadius.circular(16)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Icon(
                                  widget.dark
                                      ? Icons.dark_mode_outlined
                                      : Icons.light_mode_outlined,
                                  size: 19),
                              Text(widget.dark ? '深色模式' : '浅色模式')
                                  .large()
                                  .semiBold(),
                            ]),
                        _sample('品牌原色', colors.brand, original),
                        const Divider(),
                        _sample('默认', colors.primary, ink),
                        _sample('悬停', colors.primaryHover, ink),
                        _sample('按下', colors.primaryPressed, ink),
                        _sample('弱强调', colors.primarySubtle,
                            colors.primarySubtleForeground),
                        const Divider(),
                        Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              PrimaryButton(
                                  onPressed: () =>
                                      setState(() => saved = !saved),
                                  child: Text(saved ? '已保存' : '保存更改')),
                              OutlineButton(
                                  onPressed: () => setState(() {
                                        checked = true;
                                        enabled = true;
                                        saved = false;
                                      }),
                                  child: const Text('重置')),
                              DestructiveButton(
                                  onPressed: () => setState(() {
                                        checked = false;
                                        enabled = false;
                                        saved = false;
                                      }),
                                  child: const Text('清空')),
                            ]),
                        Wrap(
                            spacing: 20,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Checkbox(
                                  state: checked
                                      ? CheckboxState.checked
                                      : CheckboxState.unchecked,
                                  onChanged: (v) => setState(() =>
                                      checked = v == CheckboxState.checked),
                                  trailing: const Text('提醒')),
                              Switch(
                                  value: enabled,
                                  onChanged: (v) => setState(() => enabled = v),
                                  trailing: const Text('同步')),
                              Text('强调文字',
                                  style: TextStyle(color: colors.primaryText)),
                            ]),
                      ]).gap(14),
                ))));
  }

  Widget _sample(String title, Color fill, Color ink) =>
      LayoutBuilder(builder: (context, box) {
        final ratio = _ratio(fill, ink);
        return Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Container(
                  width: box.maxWidth < 200
                      ? box.maxWidth
                      : box.maxWidth < 290
                          ? 100
                          : 116,
                  alignment: Alignment.center,
                  padding:
                      const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                  decoration: BoxDecoration(
                      color: fill,
                      borderRadius:
                          BorderRadius.circular(Theme.of(context).radiusMd)),
                  child: Text('Aa  $title',
                      style:
                          TextStyle(color: ink, fontWeight: FontWeight.w600))),
              if (box.maxWidth >= 200 && box.maxWidth < 290)
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text(_hex(fill)).mono().small(),
                  Text(ratio).mono().small(),
                ])
              else ...[
                Text(_hex(fill)).mono().small(),
                Text(ratio).mono().small(),
              ],
            ]);
      });
}
