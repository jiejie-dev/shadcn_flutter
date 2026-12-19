import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final platform in [TargetPlatform.macOS, TargetPlatform.android]) {
    testWidgets('Button morphs between rectangle and circle on $platform',
        (tester) async {
      bool isCircle = false;
      const Color buttonColor = Color(0xFF00FF00);

      await tester.pumpWidget(
        ShadcnApp(
          theme: ThemeData(platform: platform),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                child: Center(
                  child: Button(
                    style: ButtonStyle.outline(
                      shape:
                          isCircle ? ButtonShape.circle : ButtonShape.rectangle,
                    ).withBackgroundColor(
                        color: buttonColor, hoverColor: buttonColor),
                    onPressed: () {
                      setState(() {
                        isCircle = !isCircle;
                      });
                    },
                    child: const Text('Button'),
                  ),
                ),
              );
            },
          ),
        ),
      );

      final buttonFinder = find.byType(Button);
      expect(buttonFinder, findsOneWidget);

      // Get the Clickable's internal OverflowDecoratedBox
      Decoration getDecoration() {
        final decoratedBox =
            tester.widget<OverflowDecoratedBox>(find.descendant(
          of: buttonFinder,
          matching: find.byType(OverflowDecoratedBox),
        ));
        return decoratedBox.decoration;
      }

      void expectShape(BoxShape shape) {
        final decoration = getDecoration() as BoxDecoration;
        expect(decoration.shape, shape);
        expect(decoration.color, buttonColor);
        if (shape == BoxShape.circle) expect(decoration.borderRadius, isNull);
      }

      expectShape(BoxShape.rectangle);
      for (final target in [BoxShape.circle, BoxShape.rectangle]) {
        final previous = isCircle;
        await tester.tap(find.text('Button'));
        await tester.pump();
        if (platform == TargetPlatform.android) {
          // Touch feedback precedes onPressed; the morph starts afterwards.
          expect(isCircle, previous);
          await tester.pump(kDefaultDuration);
        }
        expect(isCircle, !previous);
        await tester.pump(kDefaultDuration ~/ 2);
        final middle = getDecoration() as ShapeDecoration;
        expect(middle.color, buttonColor);
        expect(middle.shape, isA<ShapeBorder>());
        await tester.pumpAndSettle();
        expectShape(target);
      }
    });
  }
}
