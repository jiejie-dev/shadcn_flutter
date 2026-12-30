import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final h in [
    const PopoverOverlayHandler(),
    const FixedTooltipOverlayHandler(),
  ]) {
    for (final mode in [
      'normal',
      'edge',
      'edgeOffset',
      'grow',
      'fixed',
      'freeze',
      'detach',
      'lostFirst',
      'other',
      'fixedOffset',
    ]) {
      testWidgets('${h.runtimeType} linked geometry $mode', (t) async {
        final phase = ValueNotifier(0);
        final link = LayerLink();
        final key = GlobalKey<OverlayHandlerStateMixin>();
        addTearDown(phase.dispose);
        int tick = 0, tapped = 0;
        await t.pumpWidget(
          ShadcnApp(
            home: Stack(
              children: [
                const Center(child: Text('independent')),
                ValueListenableBuilder<int>(
                  valueListenable: phase,
                  builder: (_, i, _) => Positioned(
                    left: mode == 'edgeOffset'
                        ? 601.0
                        : mode == 'edge'
                        ? 715.0
                        : 100.0 + i * 50,
                    top: mode == 'edge' ? 553.0 : 100.0,
                    child: i == 2 || mode == 'lostFirst'
                        ? const SizedBox()
                        : CompositedTransformTarget(
                            link: link,
                            child: SizedBox(
                              width: 80.0 + i * 80,
                              height: 24,
                              child: const Text('anchor'),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
        await t.pumpAndSettle();
        final ctx = t.element(
          find.text(
            ['lostFirst', 'other'].contains(mode) ? 'independent' : 'anchor',
          ),
        );
        final entry = h.show<String>(
          context: ctx,
          key: key,
          alignment: Alignment.topLeft,
          anchorAlignment: Alignment.bottomLeft,
          position: mode == 'fixedOffset' ? const Offset(245, 190) : null,
          offset: mode == 'edgeOffset'
              ? const Offset(60, 4)
              : const Offset(0, 4),
          allowInvertHorizontal: mode != 'edgeOffset',
          margin: mode == 'edgeOffset' ? const EdgeInsets.all(10) : null,
          builder: (_) => GestureDetector(
            onTap: () => tapped++,
            child: const SizedBox(width: 180, height: 100, child: Text('body')),
          ),
          layerLink: ['normal', 'detach', 'fixedOffset'].contains(mode)
              ? null
              : link,
          follow: !['freeze', 'detach'].contains(mode),
          widthConstraint: mode == 'grow'
              ? PopoverConstraint.anchorFixedSize
              : PopoverConstraint.flexible,
          onTickFollow: (_) => tick++,
        );
        await t.pumpAndSettle();
        final body = find.text('body');
        if (mode == 'lostFirst') {
          expect(body, findsNothing);
          expect(entry.isCompleted, isTrue);
        } else {
          final before = t.getRect(body);
          phase.value = 1;
          await t.pumpAndSettle();
          final after = t.getRect(body);
          if (mode == 'edgeOffset') {
            expect(before.right, 790);
            expect(after.right, 790);
          } else if (mode == 'edge') {
            for (final rect in [before, after]) {
              expect(rect.right, lessThan(800));
              expect(rect.bottom, lessThan(553));
            }
          } else if (['fixed', 'other', 'grow'].contains(mode)) {
            expect(before.topLeft, const Offset(100, 128));
            expect(after.topLeft, const Offset(150, 128));
            expect(tick, greaterThan(0));
            if (mode == 'grow') {
              expect(before.width, 80);
              expect(after.width, 160);
            }
          } else if (mode == 'normal' && h is PopoverOverlayHandler) {
            expect(after.left - before.left, 50);
          } else {
            expect(after, before);
            expect(tick, 0);
            if (mode == 'freeze') {
              expect(before.topLeft, const Offset(100, 128));
            }
            if (mode == 'fixedOffset') {
              expect(before.topLeft, const Offset(245, 194));
            }
          }
          await t.tap(body);
          expect(tapped, 1);
          phase.value = 2;
          await t.pumpAndSettle();
          if (!['detach', 'fixedOffset'].contains(mode)) {
            expect(entry.isCompleted, isTrue);
          }
        }
        entry.remove();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }
}
