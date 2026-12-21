import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  testWidgets('触控密度和移动紧凑模式均保留图标按钮边缘点击', (tester) async {
    var taps = 0;
    for (final density in ComponentDensity.values) {
      for (final platform in [TargetPlatform.android, TargetPlatform.windows]) {
        final theme = ThemeData(
          style: ShadcnStyle.felorx,
          platform: platform,
          density: density.resolve(platform: platform),
        );
        await tester.pumpWidget(
          ShadcnApp(
            theme: theme,
            home: Center(
              child: IconButton.ghost(
                density: ButtonDensity.iconDense,
                icon: const Icon(Icons.close, size: 16),
                onPressed: () => taps++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byType(IconButton));
        expect(tester.getSize(find.byIcon(Icons.close)), const Size.square(16));
        if (platform == TargetPlatform.android ||
            density == ComponentDensity.comfortable) {
          expect(rect.size, const Size.square(44));
          final before = taps;
          await tester.tapAt(rect.topLeft + const Offset(2, 2));
          await tester.pumpAndSettle();
          expect(taps, before + 1);
        } else {
          expect(rect.width, lessThan(44));
        }
      }
    }
  });

  test('自动密度遵循平台、主指针和显式配置', () {
    const auto = ComponentDensity.automatic;
    final compact = ComponentDensity.compact.resolve();
    final comfortable = ComponentDensity.comfortable.resolve();
    for (final platform in TargetPlatform.values) {
      final expected =
          [
            TargetPlatform.android,
            TargetPlatform.iOS,
            TargetPlatform.fuchsia,
          ].contains(platform)
          ? comfortable
          : compact;
      final theme = ThemeData(style: ShadcnStyle.felorx, platform: platform);
      expect(theme.density, expected);
      expect(
        theme.copyWith(platform: () => TargetPlatform.iOS).density,
        comfortable,
      );
      expect(
        theme
            .copyWith(
              density: () => Density.defaultDensity,
              platform: () => TargetPlatform.android,
            )
            .density,
        Density.defaultDensity,
      );
      expect(
        ThemeData(style: ShadcnStyle.nova, platform: platform).density,
        Density.reducedDensity,
      );
    }
    expect(
      auto.resolve(platform: TargetPlatform.windows, coarsePointer: true),
      comfortable,
    );
    expect(
      auto.resolve(platform: TargetPlatform.android, coarsePointer: false),
      compact,
    );
    expect(ComponentDensity.standard.resolve(), Density.defaultDensity);
  });

  for (final touch in [false, true]) {
    testWidgets('窗口缩放不改变 Felorx 控件密度和触控区域 touch=$touch', (tester) async {
      final theme = ThemeData(
        style: ShadcnStyle.felorx,
        platform: touch ? TargetPlatform.android : TargetPlatform.macOS,
      );
      expect(theme.radiusMd, closeTo(touch ? 10 : 8, .01));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ShadcnApp(
          theme: theme,
          home: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PrimaryButton(onPressed: () {}, child: const Text('Save')),
                const TextField(placeholder: Text('Name')),
                Select<int>(
                  value: 1,
                  onChanged: (_) {},
                  itemBuilder: (_, v) => const Text('Today'),
                  popup: (_) => const SizedBox(),
                ),
                Switch(value: true, onChanged: (_) {}),
              ],
            ),
          ),
        ),
      );
      for (final width in [320.0, 700.0, 1400.0]) {
        await tester.binding.setSurfaceSize(Size(width, 800));
        await tester.pumpAndSettle();
        for (final type in [TextField, Select<int>, PrimaryButton]) {
          final finder = find.byType(type);
          expect(Theme.of(tester.element(finder)).style, ShadcnStyle.felorx);
          expect(
            tester.getSize(finder).height,
            closeTo(
              touch
                  ? 44
                  : type == PrimaryButton
                  ? 34
                  : 36,
              .01,
            ),
            reason: '$type $width',
          );
        }
        if (touch) {
          expect(
            tester.getSize(find.byType(Switch)).shortestSide,
            greaterThanOrEqualTo(44),
          );
        }
      }
    });
  }
}
