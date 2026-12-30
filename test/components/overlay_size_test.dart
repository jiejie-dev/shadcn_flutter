import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final h in [
    const PopoverOverlayHandler(),
    const FixedTooltipOverlayHandler(),
  ]) {
    for (final mode in [
      'pos',
      'raw',
      'height',
      'min',
      'max',
      'valid',
      'lost',
    ]) {
      testWidgets('${h.runtimeType} size $mode', (t) async {
        final link = LayerLink();
        await t.pumpWidget(
          ShadcnApp(
            home: Center(
              child: CompositedTransformTarget(
                link: link,
                child: const SizedBox(
                  width: 150,
                  height: 40,
                  child: Text('anchor'),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final handle = h.show(
          context: t.element(find.text('anchor')),
          alignment: Alignment.topLeft,
          position: mode == 'pos' ? const Offset(150, 100) : null,
          layerLink: mode == 'valid'
              ? link
              : mode == 'lost'
              ? LayerLink()
              : null,
          widthConstraint: mode == 'min'
              ? PopoverConstraint.anchorMinSize
              : mode == 'max'
              ? PopoverConstraint.anchorMaxSize
              : mode == 'height'
              ? PopoverConstraint.flexible
              : PopoverConstraint.anchorFixedSize,
          heightConstraint: mode == 'height'
              ? PopoverConstraint.anchorFixedSize
              : PopoverConstraint.flexible,
          builder: (_) =>
              const SizedBox(width: 110, height: 75, child: Text('body')),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        if (mode == 'lost') {
          expect(handle.isCompleted, isTrue);
        } else {
          final size = t.getSize(find.text('body'));
          expect(size.width, mode == 'height' || mode == 'max' ? 110 : 150);
          expect(size.height, mode == 'height' ? 40 : 75);
        }
        handle.remove();
        await t.pumpAndSettle();
      });
    }
  }
}
