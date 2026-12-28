import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

Widget _app(
  Widget child, {
  double scale = 1,
  bool rtl = false,
  bool reduced = false,
}) => ShadcnApp(
  theme: ThemeData(
    style: ShadcnStyle.felorx,
    platform: TargetPlatform.android,
    density: ComponentDensity.compact.resolve(),
  ),
  home: MediaQuery(
    data: MediaQueryData(
      textScaler: TextScaler.linear(scale),
      disableAnimations: reduced,
    ),
    child: Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Center(child: child),
    ),
  ),
);
void main() {
  testWidgets('disabling releases visual feedback without a delayed callback', (
    t,
  ) async {
    final states = WidgetStatesController();
    int count = 0;
    Widget build(bool enabled) => _app(
      Clickable(
        enabled: enabled,
        statesController: states,
        onPressed: enabled ? () => count++ : null,
        child: const Text('submit'),
      ),
    );
    await t.pumpWidget(build(true));
    await t.tap(find.text('submit'));
    expect(count, 1);
    await t.pumpWidget(build(false));
    expect(states.value, isNot(contains(WidgetState.pressed)));
    await t.tap(find.text('submit'));
    await t.pumpAndSettle();
    expect(count, 1);
    await t.pumpWidget(const SizedBox());
    states.dispose();
  });
  testWidgets(
    'reduced motion settles and progress reports its normalized value',
    (t) async {
      await t.pumpWidget(
        _app(
          const Column(
            children: [Progress(), Progress(progress: 25, max: 100)],
          ),
          reduced: true,
        ),
      );
      await t.pumpAndSettle(
        const Duration(milliseconds: 50),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 1),
      );
      final progress = find.byType(LinearProgressIndicator).last;
      expect(t.getSemantics(progress), isSemantics(value: '25%'));
    },
  );
  testWidgets('localized input actions use current locale', (t) async {
    for (final lang in ['en', 'zh', 'ja', 'ar']) {
      final locale = Locale(lang);
      await t.pumpWidget(
        ShadcnApp(
          locale: locale,
          supportedLocales: ShadcnLocalizations.supportedLocales,
          localizationsDelegates: ShadcnLocalizations.localizationsDelegates,
          home: const TextField(
            initialValue: 'abc',
            features: [InputFeature.copy(), InputFeature.paste()],
          ),
        ),
      );
      await t.pumpAndSettle();
      final strings = lookupShadcnLocalizations(locale);
      expect(find.bySemanticsLabel(strings.menuCopy), findsOneWidget);
      expect(find.bySemanticsLabel(strings.menuPaste), findsOneWidget);
    }
  });
  testWidgets('slider keeps edge taps reachable on compact touch screens', (
    t,
  ) async {
    double? next;
    final slider = Slider(
      value: const SliderValue.single(.5),
      onChanged: (v) => next = v.value,
    );
    await t.pumpWidget(_app(slider));
    final bounds = t.getRect(find.byWidget(slider));
    expect(bounds.height, 44);
    await t.tapAt(bounds.topLeft + const Offset(100, 2));
    await t.pumpAndSettle();
    expect(next, lessThan(.5));
  });

  testWidgets(
    'compact touch targets accept edge taps without stretching glyphs',
    (t) async {
      int taps = 0;
      for (final child in <Widget>[
        Switch(value: false, onChanged: (_) => taps++),
        Checkbox(state: CheckboxState.unchecked, onChanged: (_) => taps++),
        RadioGroup<int>(
          value: 0,
          onChanged: (_) => taps++,
          child: const RadioItem<int>(value: 1),
        ),
      ]) {
        await t.pumpWidget(_app(child));
        final area = t.getRect(find.byWidget(child));
        expect(area.size, const Size.square(44));
        final before = taps;
        await t.tapAt(area.topLeft + const Offset(2, 2));
        expect(taps, before + 1);
        await t.pumpAndSettle();
      }
    },
  );
  testWidgets('semantics expose roles, values and disabled state', (t) async {
    Future<void> check(Widget w, Matcher matcher) async {
      await t.pumpWidget(_app(w));
      await t.pumpAndSettle();
      expect(
        t.getSemantics(
          w is IconButton ? find.bySemanticsLabel('关闭') : find.byWidget(w),
        ),
        matcher,
      );
    }

    await check(
      Switch(value: true, onChanged: (_) {}),
      isSemantics(isToggled: true, isEnabled: true, hasTapAction: true),
    );
    await check(
      const Switch(value: false, onChanged: null),
      isSemantics(isEnabled: false, hasTapAction: false),
    );
    await check(
      Checkbox(state: CheckboxState.checked, enabled: false, onChanged: (_) {}),
      isSemantics(isChecked: true, isEnabled: false, hasTapAction: false),
    );
    await check(
      Checkbox(
        state: CheckboxState.indeterminate,
        tristate: true,
        onChanged: (_) {},
      ),
      isSemantics(isCheckStateMixed: true),
    );
    await check(
      IconButton.ghost(
        semanticLabel: '关闭',
        icon: const Icon(Icons.close),
        onPressed: () {},
      ),
      isSemantics(isButton: true, label: '关闭'),
    );
  });
  testWidgets('long control labels stay within the actual available width', (
    t,
  ) async {
    addTearDown(() => t.binding.setSurfaceSize(null));
    for (final w in [320, 390, 600, 699, 700, 800, 1024, 1440]) {
      await t.binding.setSurfaceSize(Size(w.toDouble(), 1400));
      for (final scale in [1.0, 1.25, 1.5, 2.0]) {
        const label = Text('Automatically download updates on Wi-Fi 自动下载更新');
        for (final control in [
          Switch(value: true, onChanged: (_) {}, trailing: label),
          Checkbox(
            state: CheckboxState.checked,
            onChanged: (_) {},
            trailing: label,
          ),
          RadioGroup<int>(
            value: 0,
            onChanged: (_) {},
            child: const RadioItem<int>(value: 0, trailing: label),
          ),
        ]) {
          await t.pumpWidget(
            _app(control, scale: scale, rtl: w == 699 || w == 320),
          );
          final bounds = t.getRect(find.byWidget(label));
          expect(bounds.left, greaterThanOrEqualTo(-0.01));
          expect(bounds.right, lessThanOrEqualTo(w + .01));
          expect(t.takeException(), isNull);
        }
      }
    }
  });
  testWidgets('Space activates switch, disabled control is skipped', (t) async {
    int n = 0;
    await t.pumpWidget(
      _app(
        Column(
          children: [
            const Switch(value: false, onChanged: null),
            Switch(value: false, onChanged: (_) => n++),
          ],
        ),
      ),
    );
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.space);
    expect(n, 1);
  });
}
