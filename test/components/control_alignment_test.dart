import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../test_helper.dart';

const _samples = {
  'SC': '设置',
  'Latin': 'Save',
  'JP': 'せってい',
  'KR': '저장',
  'Devanagari': 'सहेजें',
  'Thai': 'บันทึก',
  'Arabic': 'حِفْظ',
};

Future<void> _fonts() async {
  for (final family in _samples.keys) {
    final data = family == 'Latin'
        ? rootBundle.load('packages/shadcn_flutter/lib/fonts/Geist-Regular.otf')
        : File(
            'test/fixtures/fonts/NotoSans$family-Regular.ttf',
          ).readAsBytes().then(ByteData.sublistView);
    await (FontLoader(family)..addFont(data)).load();
  }
  await (FontLoader('packages/shadcn_flutter/LucideIcons')..addFont(
        rootBundle.load('packages/shadcn_flutter/lib/icons/LucideIcons.ttf'),
      ))
      .load();
}

Widget _sample(String family, ShadcnStyle style, ColorScheme palette) {
  final word = _samples[family]!;
  final typography = const Typography.geist().copyWith(
    sans: () => TextStyle(fontFamily: family),
  );
  final theme = ThemeData(
    style: style,
    colorScheme: palette,
    typography: typography,
  );
  return Theme(
    data: theme,
    child: DefaultTextStyle.merge(
      style: TextStyle(fontFamily: family, color: palette.foreground),
      child: Directionality(
        textDirection: family == 'Arabic'
            ? TextDirection.rtl
            : TextDirection.ltr,
        child: SizedBox(
          width: 158,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(height: 32, child: TextField(placeholder: Text(word))),
                SizedBox(
                  height: 32,
                  child: TextField(
                    initialValue: word,
                    features: const [
                      InputFeature.leading(Icon(LucideIcons.search, size: 16)),
                    ],
                  ),
                ),
                SizedBox(
                  height: 32,
                  width: double.infinity,
                  child: Select<int>(
                    value: 1,
                    itemBuilder: (_, v) => Text(word),
                    onChanged: (_) {},
                    popup: (_) => const SizedBox(),
                  ),
                ),
                Tabs(
                  index: 0,
                  onChanged: (_) {},
                  children: [TabItem(child: Text(word))],
                ),
                Checkbox(
                  state: CheckboxState.unchecked,
                  onChanged: (_) {},
                  trailing: Text(word),
                ),
                MenuGroup(
                  direction: Axis.vertical,
                  autofocus: false,
                  builder: (_, children) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                  children: [
                    MenuLabel(child: Text(word)),
                    MenuButton(child: Text(word), onPressed: (_) {}),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    OutlineBadge(child: Text(word)),
                    Chip(child: Text(word)),
                  ],
                ),
              ],
            ).gap(4),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(_fonts);
  for (final dark in [false, true]) {
    testWidgets('七种语言在五种风格下的紧凑控件与菜单 dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final palette = dark ? ColorSchemes.darkZinc : ColorSchemes.lightZinc;
      const key = ValueKey('alignment');
      await tester.pumpWidget(
        SimpleApp(
          theme: ThemeData(colorScheme: palette),
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: palette.background,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final style in ShadcnStyle.values)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final language in _samples.keys)
                            _sample(language, style, palette),
                        ],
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
        matchesGoldenFile('../goldens/controls_${dark ? "dark" : "light"}.png'),
      );
    });
  }
  for (final style in ShadcnStyle.values) {
    testWidgets('${style.label} 高度约束与缩放不改变单行文字中心', (tester) async {
      for (final scale in [1.0, 1.25, 1.5, 2.0]) {
        final keys = <GlobalKey>[];
        Widget box(double? height, Widget child) {
          final k = GlobalKey();
          keys.add(k);
          return SizedBox(key: k, height: height, width: 200, child: child);
        }

        await tester.pumpWidget(
          SimpleApp(
            theme: ThemeData(
              style: style,
              typography: const Typography.geist().copyWith(
                sans: () => const TextStyle(fontFamily: 'SC'),
              ),
            ),
            child: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final h in <double?>[null, 28, 32, 36, 40, 44, 48])
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          box(h, const TextField(initialValue: '设置')),
                          box(h, const TextField(placeholder: Text('设置'))),
                          box(
                            h,
                            Select<int>(
                              value: 1,
                              itemBuilder: (_, v) => const Text('设置'),
                              onChanged: (_) {},
                              popup: (_) => const SizedBox(),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final (i, k) in keys.indexed) {
          final outer = find.byKey(k);
          final inner = find.descendant(
            of: outer,
            matching: i % 3 == 0 ? find.byType(EditableText) : find.text('设置'),
          );
          expect(
            tester.getCenter(inner).dy,
            closeTo(tester.getCenter(outer).dy, .01),
            reason: '$scale / $i',
          );
          if (i % 3 == 2) {
            final natural = find.descendant(
              of: find.byKey(keys[2]),
              matching: find.text('设置'),
            );
            expect(
              tester.getSize(inner).height,
              tester.getSize(natural).height,
            );
          }
        }
      }
    });
  }
  testWidgets('焦点、组合文字、清空与图标保持居中，显式对齐和多行输入保留顶部', (tester) async {
    const field = ValueKey('field');
    await tester.pumpWidget(
      SimpleApp(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                height: 48,
                child: TextField(
                  key: field,
                  placeholder: Text('Save'),
                  features: [
                    InputFeature.trailing(Icon(LucideIcons.check, size: 16)),
                  ],
                ),
              ),
              const SizedBox(
                height: 80,
                child: TextField(textAlignVertical: TextAlignVertical.top),
              ),
              const SizedBox(
                height: 120,
                child: TextField(maxLines: 3, placeholder: Text('Notes')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final editor = find.byType(EditableText).first;
    final center = tester.getCenter(find.byKey(field)).dy;
    expect(tester.getCenter(find.text('Save')).dy, closeTo(center, .01));
    await tester.showKeyboard(editor);
    const value = TextEditingValue(
      text: 'Sa',
      selection: TextSelection.collapsed(offset: 2),
      composing: TextRange(start: 0, end: 2),
    );
    tester.testTextInput.updateEditingValue(value);
    await tester.pump();
    expect(tester.widget<EditableText>(editor).controller.value, value);
    expect(tester.getCenter(editor).dy, closeTo(center, .01));
    expect(
      tester.getCenter(find.byIcon(LucideIcons.check)).dy,
      closeTo(center, .01),
    );
    await tester.enterText(editor, '');
    await tester.pump();
    expect(tester.getCenter(find.text('Save')).dy, closeTo(center, .01));
    for (final i in [1, 2]) {
      expect(
        tester.getCenter(find.byType(EditableText).at(i)).dy,
        lessThan(tester.getCenter(find.byType(TextField).at(i)).dy),
      );
    }
  });
  testWidgets('复合输入、选项和弹层在紧凑高度下保留垂直中心', (tester) async {
    await tester.pumpWidget(
      SimpleApp(
        theme: ThemeData(
          style: ShadcnStyle.maia,
          typography: const Typography.geist().copyWith(
            sans: () => const TextStyle(fontFamily: 'Latin'),
          ),
        ),
        child: Center(
          child: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 32, child: PhoneInput()),
                const FormattedInput(
                  initialValue: FormattedValue([
                    InputPart.editable(
                      length: 2,
                      width: 56,
                      placeholder: Text('MM'),
                    ),
                    InputPart.static('/'),
                    InputPart.editable(
                      length: 2,
                      width: 56,
                      placeholder: Text('YY'),
                    ),
                  ]),
                ),
                SizedBox(
                  height: 32,
                  child: ChipInput<String>(
                    initialChips: const ['Tag'],
                    chipBuilder: (_, tag) => Text(tag),
                    onChipSubmitted: (v) => v,
                  ),
                ),
                SizedBox(
                  height: 32,
                  child: MultiSelect<int>(
                    value: const [1],
                    onChanged: (_) {},
                    popup: (_) => const SizedBox(),
                    itemBuilder: (_, v) =>
                        MultiSelectChip(value: v, child: const Text('Item')),
                  ),
                ),
                SizedBox(
                  height: 32,
                  child: Select<int>(
                    value: null,
                    onChanged: (_) {},
                    placeholder: const Text('Choose'),
                    itemBuilder: (_, v) => Text('$v'),
                    popup: const SelectPopup.noVirtualization(
                      items: SelectItemList(
                        children: [
                          SelectLabel(child: Text('Group')),
                          SelectItemButton(value: 1, child: Text('Option')),
                        ],
                      ),
                    ).call,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    void aligned(Finder label, Finder parent) {
      expect(
        tester.getCenter(label).dy,
        closeTo(tester.getCenter(parent).dy, 0.51),
        reason: label.toString(),
      );
    }

    aligned(find.byType(EditableText).first, find.byType(PhoneInput));
    for (final label in ['MM', '/', 'YY']) {
      aligned(find.text(label), find.byType(FormattedInput));
    }
    aligned(find.text('Tag'), find.byType(ChipInput<String>));
    aligned(find.text('Item'), find.byType(MultiSelect<int>));
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    aligned(find.text('Group'), find.byType(SelectLabel));
    aligned(find.text('Option'), find.byType(SelectItemButton<int>));
    await tester.tap(find.text('Option'));
    await tester.pumpAndSettle();
    expect(find.text('Option'), findsNothing);
  });
}
