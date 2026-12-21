import 'package:flutter/rendering.dart'
    show RenderEditable, RenderParagraph, RenderProxyBox;
import 'package:shadcn_flutter/shadcn_flutter.dart';

const _languages = {
  '中文': ['设置', '保存'],
  '英语': ['Settings', 'Save'],
  '日语': ['設定', '保存'],
  '韩语': ['설정', '저장'],
  '印地语': ['सेटिंग', 'सहेजें'],
  '泰语': ['ตั้งค่า', 'บันทึก'],
  '阿拉伯语': ['تَأْكِيد', 'حِفْظ'],
};

class AlignmentPreview extends StatefulWidget {
  const AlignmentPreview({super.key});
  @override
  State<AlignmentPreview> createState() => _AlignmentPreviewState();
}

class _AlignmentPreviewState extends State<AlignmentPreview> {
  String language = '中文';
  ShadcnStyle? style;
  double? height = 32;
  double scale = 1;
  bool? dark;
  bool? rtl;
  bool icons = true,
      guides = true,
      boxes = false,
      disabled = false,
      invalid = false,
      mono = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = dark ?? theme.brightness == Brightness.dark;
    final direction =
        (rtl ?? language == '阿拉伯语') ? TextDirection.rtl : TextDirection.ltr;
    final styles = style == null ? ShadcnStyle.values : [style!];
    Widget option(String text, bool selected, VoidCallback change) => Semantics(
        selected: selected,
        child: selected
            ? PrimaryButton(onPressed: change, child: Text(text))
            : OutlineButton(onPressed: change, child: Text(text)));
    Widget group(String title, List<Widget> children) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title).small().muted(),
          const Gap(6),
          Wrap(spacing: 6, runSpacing: 6, children: children),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      group('组件风格', [
        option('全部对比', style == null, () => setState(() => style = null)),
        for (final v in ShadcnStyle.values)
          option(v.label, style == v, () => setState(() => style = v)),
      ]),
      group('语言', [
        for (final v in _languages.keys)
          option(
              v,
              language == v,
              () => setState(() {
                    language = v;
                    rtl = null;
                  })),
      ]),
      group('输入框与选择框高度', [
        option('自然', height == null, () => setState(() => height = null)),
        for (final v in [28, 32, 36, 40, 44, 48])
          option(
              '$v', height == v, () => setState(() => height = v.toDouble())),
      ]),
      group('文字缩放', [
        for (final v in [100, 125, 150, 200])
          option(
              '$v%', scale == v / 100, () => setState(() => scale = v / 100)),
      ]),
      group('显示选项', [
        option('深色', isDark, () => setState(() => dark = !isDark)),
        option('从右到左', direction == TextDirection.rtl,
            () => setState(() => rtl = direction != TextDirection.rtl)),
        option('等宽字体', mono, () => setState(() => mono = !mono)),
        option('前后缀图标', icons, () => setState(() => icons = !icons)),
        option('禁用表单', disabled, () => setState(() => disabled = !disabled)),
        option('错误边框', invalid, () => setState(() => invalid = !invalid)),
        option('中心线', guides, () => setState(() => guides = !guides)),
        option('文字边界', boxes, () => setState(() => boxes = !boxes)),
      ]),
      const Text('橙线标记控件中心，蓝框标记文字布局区域。固定高度小于字形时，请改用自然高度。').small().muted(),
      LayoutBuilder(builder: (context, bounds) {
        final count = styles.length == 1 || bounds.maxWidth < 512
            ? 1
            : bounds.maxWidth < 1280
                ? 2
                : styles.length;
        final width = (bounds.maxWidth - 12 * (count - 1)) / count;
        return Wrap(spacing: 12, runSpacing: 12, children: [
          for (final v in styles)
            SizedBox(
                width: width,
                child: _Sample(
                  key: ValueKey((v, language)),
                  theme: theme.copyWith(
                      style: () => v,
                      density: () => v.density,
                      radius: () => v.radius,
                      colorScheme: () => isDark
                          ? ColorSchemes.darkZinc
                          : ColorSchemes.lightZinc),
                  words: _languages[language]!,
                  height: height,
                  scale: scale,
                  direction: direction,
                  icons: icons,
                  guides: guides,
                  boxes: boxes,
                  disabled: disabled,
                  invalid: invalid,
                  mono: mono,
                )),
        ]);
      }),
    ]).gap(16);
  }
}

class _Sample extends StatefulWidget {
  final ThemeData theme;
  final List<String> words;
  final double? height;
  final double scale;
  final TextDirection direction;
  final bool icons, guides, boxes, disabled, invalid, mono;
  const _Sample(
      {super.key,
      required this.theme,
      required this.words,
      required this.height,
      required this.scale,
      required this.direction,
      required this.icons,
      required this.guides,
      required this.boxes,
      required this.disabled,
      required this.invalid,
      required this.mono});
  @override
  State<_Sample> createState() => _SampleState();
}

class _SampleState extends State<_Sample> {
  int? selected = 0;
  int tab = 0;
  bool checked = true;
  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final colors = theme.colorScheme;
    final content = _controls(colors);
    return Theme(
      data: theme,
      child: Container(
        decoration: BoxDecoration(
            color: colors.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border)),
        padding: const EdgeInsets.all(14),
        child: DefaultTextStyle.merge(
          style: theme.typography.small.copyWith(color: colors.foreground),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(theme.style.label).semiBold(),
            const Gap(14),
            Directionality(
                textDirection: widget.direction,
                child: MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(widget.scale)),
                  child: DefaultTextStyle.merge(
                    style: widget.mono
                        ? theme.typography.mono
                        : theme.typography.sans,
                    child: IconTheme.merge(
                        data: IconThemeData(color: colors.foreground),
                        child: content),
                  ),
                )),
          ]),
        ),
      ),
    );
  }

  Widget _controls(ColorScheme colors) {
    final words = widget.words;
    final icon = widget.icons ? const Icon(LucideIcons.search, size: 16) : null;
    Widget sample(Widget child, {bool fixed = false}) => _Guides(
        lines: widget.guides,
        boxes: widget.boxes,
        child: SizedBox(height: fixed ? widget.height : null, child: child));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sample(
          TextField(
              enabled: !widget.disabled,
              placeholder: Text(words.first),
              features: [if (icon != null) InputFeature.leading(icon)]),
          fixed: true),
      sample(
          TextField(
              enabled: !widget.disabled,
              initialValue: words.first,
              border:
                  widget.invalid ? Border.all(color: colors.destructive) : null,
              features: [
                if (widget.icons)
                  const InputFeature.trailing(Icon(LucideIcons.check, size: 16))
              ]),
          fixed: true),
      sample(
          Select<int>(
              value: selected,
              placeholder: Text(words.first),
              canUnselect: true,
              onChanged:
                  widget.disabled ? null : (v) => setState(() => selected = v),
              itemBuilder: (_, i) =>
                  Text(words[i], maxLines: 1, overflow: TextOverflow.ellipsis),
              popup: SelectPopup.noVirtualization(
                  items: SelectItemList(children: [
                for (int i = 0; i < words.length; i++)
                  SelectItemButton(value: i, child: Text(words[i])),
              ]))),
          fixed: true),
      sample(OutlineButton(
          leading: icon,
          onPressed:
              widget.disabled ? null : () => setState(() => selected = null),
          child: Text(words[1]))),
      Wrap(spacing: 8, runSpacing: 8, children: [
        sample(OutlineBadge(child: Text(words[1]))),
        sample(Chip(child: Text(words[1]))),
      ]),
      sample(Checkbox(
          state: checked ? CheckboxState.checked : CheckboxState.unchecked,
          enabled: !widget.disabled,
          onChanged: (v) =>
              setState(() => checked = v == CheckboxState.checked),
          trailing: Text(words[1]))),
      sample(Tabs(
          index: tab,
          onChanged: (v) => setState(() => tab = v),
          children: [for (final word in words) TabItem(child: Text(word))])),
      MenuGroup(
          direction: Axis.vertical,
          autofocus: false,
          builder: (_, children) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [for (final child in children) sample(child)]),
          children: [
            MenuLabel(child: Text(words.first)),
            MenuButton(
                enabled: !widget.disabled,
                leading: icon,
                child: Text(words[1]),
                onPressed: (_) => setState(() => selected = 1))
          ]),
    ]).gap(14);
  }
}

/// Draw only during paint, without adding constraints or pointer targets.
class _Guides extends SingleChildRenderObjectWidget {
  final bool lines, boxes;
  const _Guides(
      {required this.lines, required this.boxes, required super.child});
  @override
  _GuideBox createRenderObject(BuildContext context) => _GuideBox(lines, boxes);
  @override
  void updateRenderObject(BuildContext context, _GuideBox renderObject) {
    renderObject.update(lines, boxes);
  }
}

class _GuideBox extends RenderProxyBox {
  bool lines, boxes;
  _GuideBox(this.lines, this.boxes);
  void update(bool showLines, bool showBoxes) {
    if (lines == showLines && boxes == showBoxes) return;
    lines = showLines;
    boxes = showBoxes;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (lines) {
      final start = offset + Offset(0, size.height / 2);
      context.canvas.drawLine(
          start,
          start + Offset(size.width, 0),
          Paint()
            ..color = const Color(0xAAF97316)
            ..strokeWidth = 1);
    }
    if (boxes) {
      final pen = Paint()
        ..color = const Color(0xBB0EA5E9)
        ..style = PaintingStyle.stroke;
      void outline(RenderObject node) {
        if (node is RenderBox &&
            (node is RenderEditable || node is RenderParagraph) &&
            node.hasSize) {
          context.canvas.drawRect(
              (node.localToGlobal(Offset.zero, ancestor: this) + offset) &
                  node.size,
              pen);
        } else {
          node.visitChildren(outline);
        }
      }

      visitChildren(outline);
    }
  }
}
