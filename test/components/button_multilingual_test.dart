import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../test_helper.dart';

const _samples = [
  (
    font: 'NotoSansDevanagari',
    language: 'hi',
    save: 'सहेजें',
    confirm: 'पुष्टि करें',
  ),
  (font: 'NotoSansThai', language: 'th', save: 'บันทึก', confirm: 'ยืนยัน'),
  (font: 'NotoSansArabic', language: 'ar', save: 'حِفْظ', confirm: 'تَأْكِيد'),
];

void main() {
  setUpAll(() async {
    final icons = FontLoader('packages/shadcn_flutter/LucideIcons');
    icons.addFont(
      rootBundle.load('packages/shadcn_flutter/lib/icons/LucideIcons.ttf'),
    );
    await icons.load();
    for (final sample in _samples) {
      final family = sample.font;
      final bytes = await File(
        'test/fixtures/fonts/$family-Regular.ttf',
      ).readAsBytes();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  for (final dark in [false, true]) {
    testWidgets('印地语、泰语和阿拉伯语按钮的字形、附标与方向 dark=$dark', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 880));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final palette = dark ? ColorSchemes.darkZinc : ColorSchemes.lightZinc;
      const key = ValueKey('multilingual-buttons');
      await tester.pumpWidget(
        SimpleApp(
          child: Center(
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: palette.background,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final style in ShadcnStyle.values)
                      Theme(
                        data: ThemeData(style: style, colorScheme: palette),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final sample in _samples)
                              Directionality(
                                textDirection: sample.language == 'ar'
                                    ? TextDirection.rtl
                                    : TextDirection.ltr,
                                child: SizedBox(
                                  width: 230,
                                  height: 164,
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceEvenly,
                                    children: [
                                      for (final compact in [false, true])
                                        SizedBox(
                                          height: compact ? 32 : null,
                                          child: PrimaryButton(
                                            onPressed: () {},
                                            child: Text(
                                              sample.save,
                                              locale: Locale(sample.language),
                                              style: TextStyle(
                                                fontFamily: sample.font,
                                              ),
                                            ),
                                          ),
                                        ),
                                      OutlineButton(
                                        onPressed: () {},
                                        leading: const Icon(
                                          LucideIcons.check,
                                          size: 16,
                                        ),
                                        child: Text(
                                          sample.confirm,
                                          locale: Locale(sample.language),
                                          textScaler: const TextScaler.linear(
                                            1.5,
                                          ),
                                          style: TextStyle(
                                            fontFamily: sample.font,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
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
      for (final sample in _samples) {
        final labels = find.text(sample.save);
        expect(labels, findsNWidgets(2 * ShadcnStyle.values.length));
        for (final style in ShadcnStyle.values) {
          final normal = labels.at(style.index * 2);
          final tight = labels.at(style.index * 2 + 1);
          // The short button must not clip marks above or below the baseline.
          expect(
            tester.getSize(tight),
            tester.getSize(normal),
            reason: '${sample.font} ${style.label}',
          );
          final button = find.ancestor(
            of: tight,
            matching: find.byType(PrimaryButton),
          );
          expect(tester.getSize(button).height, 32);
          expect(
            tester.getCenter(tight).dy,
            closeTo(tester.getCenter(button).dy, .01),
          );
          final confirm = find.text(sample.confirm).at(style.index);
          final outline = find.ancestor(
            of: confirm,
            matching: find.byType(OutlineButton),
          );
          final icon = find.descendant(
            of: outline,
            matching: find.byIcon(LucideIcons.check),
          );
          expect(
            tester.getCenter(icon).dy,
            closeTo(tester.getCenter(confirm).dy, .01),
          );
          expect(
            tester.getCenter(icon).dx > tester.getCenter(confirm).dx,
            sample.language == 'ar',
          );
        }
      }
      await expectLater(
        find.byKey(key),
        matchesGoldenFile(
          '../goldens/buttons_multilingual_${dark ? "dark" : "light"}.png',
        ),
      );
    });
  }
}
