import 'package:shadcn_flutter/shadcn_flutter.dart';

/// Uses the actual widgets so interactions and text layout can be compared.
class StyleComparison extends StatelessWidget {
  final List<ShadcnStyle> styles;
  final ColorScheme palette;
  final double textScale;
  final double? width;
  final bool useOverrides;

  const StyleComparison({
    super.key,
    required this.styles,
    required this.palette,
    this.textScale = 1,
    this.width,
    this.useOverrides = false,
  });

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    return LayoutBuilder(builder: (context, bounds) {
      const gap = 20.0;
      final capacity = ((bounds.maxWidth + gap) / ((width ?? 320) + gap))
          .floor()
          .clamp(1, styles.length);
      final columns = capacity == 3 && styles.length == 4 ? 2 : capacity;
      final cell = (bounds.maxWidth - (columns - 1) * gap) / columns;
      return Wrap(spacing: gap, runSpacing: 28, children: [
        for (final style in styles)
          SizedBox(
            key: ValueKey(style),
            width: width == null ? cell : width!.clamp(0, cell),
            child: _Example(
              theme: base.copyWith(
                style: () => style,
                colorScheme: () => palette,
                radius: () => useOverrides ? base.radius : style.radius,
                density: () => useOverrides ? base.density : style.density,
              ),
              textScale: textScale,
            ),
          ),
      ]);
    });
  }
}

class _Example extends StatefulWidget {
  final ThemeData theme;
  final double textScale;
  const _Example({required this.theme, required this.textScale});

  @override
  State<_Example> createState() => _ExampleState();
}

class _ExampleState extends State<_Example> {
  int tab = 0;
  int page = 1;
  bool notify = true;
  final name = TextEditingController(text: '设计周报');
  String saved = '设计周报';

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Widget scope(BuildContext context, Widget child) {
    final theme = widget.theme;
    return Theme(
      data: theme,
      child: MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(widget.textScale)),
        child: IconTheme.merge(
          data: IconThemeData(color: theme.colorScheme.foreground),
          child: DefaultTextStyle.merge(
            style: theme.typography.small
                .copyWith(color: theme.colorScheme.foreground, height: 1.5),
            child: child,
          ),
        ),
      ),
    );
  }

  void confirm(BuildContext context) {
    final width = context.size!.width;
    showDialog<void>(
      context: context,
      builder: (dialog) => scope(
          dialog,
          ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              child: AlertDialog(
                title: const Text('保存项目设置？'),
                content: const Text('保存后，团队成员将看到更新后的项目名称。'),
                actions: [
                  OutlineButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('继续编辑')),
                  PrimaryButton(
                      onPressed: () {
                        setState(() => saved = name.text);
                        Navigator.pop(dialog);
                      },
                      child: const Text('保存并退出')),
                ],
              ))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final gap = theme.density.baseGap * theme.scaling;
    final scheme = theme.colorScheme;
    return scope(
        context,
        ColoredBox(
          color: scheme.background,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Builder(
                builder: (context) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(theme.style.label).large().semiBold(),
                        Text(switch (theme.style) {
                          ShadcnStyle.newYork => '经典 · 平面轮廓',
                          ShadcnStyle.nova => '紧凑 · 小间距',
                          ShadcnStyle.maia => '柔和 · 大圆角',
                          ShadcnStyle.vega => '均衡 · 轻阴影',
                          ShadcnStyle.felorx => '自适应 · 双层柔光',
                        })
                            .small()
                            .muted(),
                        Tabs(
                            index: tab,
                            onChanged: (i) => setState(() => tab = i),
                            children: const [
                              TabItem(child: Text('项目')),
                              TabItem(child: Text('成员')),
                              TabItem(child: Text('记录'))
                            ]),
                        Card(
                            child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (tab == 0) ...[
                              const Text('项目名称').semiBold(),
                              TextField(
                                  controller: name,
                                  placeholder: const Text('输入名称')),
                              Checkbox(
                                state: notify
                                    ? CheckboxState.checked
                                    : CheckboxState.unchecked,
                                onChanged: (value) => setState(() =>
                                    notify = value == CheckboxState.checked),
                                trailing: const Text('接收更新通知'),
                              ),
                              Wrap(spacing: gap, runSpacing: gap, children: [
                                PrimaryButton(
                                    onPressed: () => confirm(context),
                                    child: const Text('保存')),
                                OutlineButton(
                                    onPressed: () => name.text = saved,
                                    child: const Text('重置')),
                                const PrimaryButton(
                                    onPressed: null, child: Text('归档')),
                              ]),
                            ] else if (tab == 1) ...[
                              for (final member in ['林晓', '陈乐', '周宁'])
                                Basic(
                                    leading: const Icon(LucideIcons.user),
                                    title: Text(member),
                                    subtitle: const Text('项目成员')),
                            ] else ...[
                              Text(saved).semiBold(),
                              const Text('项目设置已保存').muted(),
                              Text(notify ? '已开启更新通知' : '已关闭更新通知'),
                            ],
                          ],
                        ).gap(gap * 1.5)),
                        Alert(
                            leading: const Icon(LucideIcons.info),
                            title: const Text('有可用更新'),
                            content: const Text('下次启动时将自动安装更新。'),
                            trailing: Builder(
                                builder: (anchor) => OutlineButton(
                                      onPressed: () => showDropdown(
                                          context: anchor,
                                          builder: (context) => scope(
                                              context,
                                              const DropdownMenu(children: [
                                                MenuLabel(
                                                    child: Text('版本 2.1')),
                                                MenuDivider(),
                                                MenuButton(
                                                    child: Text('优化中文排版')),
                                                MenuButton(
                                                    child: Text('支持窄屏布局')),
                                              ]))),
                                      child: const Text('查看'),
                                    ))),
                        const Alert.destructive(
                            leading: Icon(LucideIcons.circleAlert),
                            title: Text('连接中断'),
                            content: Text('请检查网络连接后重试。')),
                        Pagination(
                            page: page,
                            totalPages: 20,
                            maxPages: 3,
                            onPageChanged: (p) => setState(() => page = p)),
                      ],
                    ).gap(gap * 1.5)),
          ),
        ));
  }
}
