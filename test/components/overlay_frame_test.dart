import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  for (final handler in [
    const PopoverOverlayHandler(),
    const FixedTooltipOverlayHandler(),
  ]) {
    for (final mode in [
      'linked',
      'inset',
      'unlinked',
      'freeze',
      'scale',
      'edge',
      'scroll',
    ]) {
      if (mode == 'unlinked' && handler is FixedTooltipOverlayHandler) continue;
      testWidgets('${handler.runtimeType} same-frame anchor $mode', (t) async {
        final link = LayerLink(),
            phase = ValueNotifier(0),
            scroll = ScrollController();
        addTearDown(phase.dispose);
        addTearDown(scroll.dispose);
        var taps = 0;
        Widget scene() => Stack(
          children: [
            const Center(child: Text('open')),
            ValueListenableBuilder<int>(
              valueListenable: phase,
              builder: (_, i, _) {
                Widget target = CompositedTransformTarget(
                  link: link,
                  child: const SizedBox(
                    width: 80,
                    height: 24,
                    child: Text('anchor'),
                  ),
                );
                if (mode == 'scale') {
                  target = Transform.scale(
                    scale: 1.5,
                    alignment: Alignment.topLeft,
                    child: target,
                  );
                }
                return Positioned(
                  left: mode == 'edge' && i > 0 ? 655 : 120.0 + i * 50,
                  top: mode == 'edge' && i > 0 ? 540 : 160,
                  child: target,
                );
              },
            ),
          ],
        );
        final inset = mode == 'inset' || mode == 'unlinked';
        await t.pumpWidget(
          ShadcnApp(
            home: inset
                ? Padding(
                    padding: const EdgeInsets.only(left: 100, top: 80),
                    child: Overlay(
                      initialEntries: [OverlayEntry(builder: (_) => scene())],
                    ),
                  )
                : mode == 'scroll'
                ? SingleChildScrollView(
                    controller: scroll,
                    child: SizedBox(height: 1200, child: scene()),
                  )
                : scene(),
          ),
        );
        await t.pumpAndSettle();
        final anchor = find.text('anchor'), panel = find.text('body');
        final entry = handler.show(
          context: t.element(mode == 'unlinked' ? anchor : find.text('open')),
          alignment: Alignment.topLeft,
          anchorAlignment: Alignment.bottomLeft,
          layerLink: mode == 'unlinked' ? null : link,
          rootOverlay: false,
          follow: mode != 'freeze',
          margin: const EdgeInsets.all(8),
          showDuration: Duration.zero,
          builder: (_) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(width: 160, height: 80, child: Text('body')),
          ),
        );
        await t.pumpAndSettle();
        final before = t.getBottomLeft(anchor);
        expect(t.getTopLeft(panel), before);
        for (final i in [1, 2, 0]) {
          if (mode == 'scroll') {
            scroll.jumpTo(40.0 * i);
          } else {
            phase.value = i;
          }
          await t.pump();
          if (mode == 'unlinked') await t.pump();
          final expected = mode == 'freeze'
              ? before
              : mode == 'edge' && i > 0
              ? const Offset(575, 460)
              : t.getBottomLeft(anchor);
          expect(t.getTopLeft(panel), expected);
          await t.tapAt(expected + const Offset(2, 2));
          expect(taps, greaterThan(0));
          taps = 0;
        }
        await t.pumpAndSettle();
        expect(t.binding.hasScheduledFrame, isFalse);
        entry.remove();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }
}
