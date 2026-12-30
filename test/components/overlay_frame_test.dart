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
      'edgeScale',
      'edgeBox',
      'width',
      'height',
      'both',
      'min',
      'max',
      'scroll',
    ]) {
      final box = mode == 'unlinked' || mode == 'edgeBox';
      if (box && handler is FixedTooltipOverlayHandler) continue;
      final edge = mode.startsWith('edge');
      final resize = const {
        'width',
        'height',
        'both',
        'min',
        'max',
      }.contains(mode);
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
                  child: SizedBox(
                    width: resize && i == 1 ? 190 : 80,
                    height: resize && i == 1 ? 96 : 24,
                    child: const Text('anchor'),
                  ),
                );
                if (mode == 'scale' ||
                    mode == 'edgeScale' ||
                    mode == 'edgeBox') {
                  target = Transform.scale(
                    scale: 1.5,
                    alignment: Alignment.topLeft,
                    child: target,
                  );
                }
                return Positioned(
                  left: edge && i > 0 ? 655 : 120.0 + i * 50,
                  top: edge && i > 0 ? 540 : 160,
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
          context: t.element(box ? anchor : find.text('open')),
          alignment: Alignment.topLeft,
          anchorAlignment: Alignment.bottomLeft,
          layerLink: box ? null : link,
          rootOverlay: false,
          follow: mode != 'freeze',
          widthConstraint: switch (mode) {
            'width' || 'both' => PopoverConstraint.anchorFixedSize,
            'min' => PopoverConstraint.anchorMinSize,
            'max' => PopoverConstraint.anchorMaxSize,
            _ => PopoverConstraint.flexible,
          },
          heightConstraint: mode == 'height' || mode == 'both'
              ? PopoverConstraint.anchorFixedSize
              : PopoverConstraint.flexible,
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
          if (box) await t.pump();
          final expected = mode == 'freeze'
              ? before
              : edge && i > 0
              ? (mode == 'edge'
                    ? const Offset(575, 460)
                    : const Offset(615, 460))
              : t.getBottomLeft(anchor);
          expect(t.getTopLeft(panel), expected);
          if (resize) {
            final w = i == 1 ? 190.0 : 80.0;
            final h = i == 1 ? 96.0 : 24.0;
            final size = Size(switch (mode) {
              'width' || 'both' => w,
              'min' => w.clamp(160.0, 190.0),
              'max' => w.clamp(80.0, 160.0),
              _ => 160,
            }, mode == 'height' || mode == 'both' ? h : 80);
            expect(t.getSize(panel), size);
            await t.tapAt(
              expected + size.bottomRight(Offset.zero) - const Offset(2, 2),
            );
            expect(taps, 1);
            taps = 0;
          }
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
