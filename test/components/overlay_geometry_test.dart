import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

class _Probe extends SingleChildRenderObjectWidget {
  const _Probe({required super.child});

  @override
  _ProbeRender createRenderObject(BuildContext context) => _ProbeRender();
}

class _ProbeRender extends RenderProxyBox {
  int layouts = 0;
  @override
  void performLayout() {
    layouts++;
    super.performLayout();
  }
}

void main() {
  for (final linked in [true, false]) {
    for (final mode in [
      PopoverConstraint.anchorFixedSize,
      PopoverConstraint.anchorMinSize,
      PopoverConstraint.anchorMaxSize,
      PopoverConstraint.flexible,
    ]) {
      testWidgets('projected constraints and unrelated frames $linked $mode', (
        t,
      ) async {
        final link = LayerLink();
        final label = ValueNotifier(0), width = ValueNotifier(80.0);
        final scale = ValueNotifier(1.5);
        addTearDown(label.dispose);
        addTearDown(width.dispose);
        addTearDown(scale.dispose);
        await t.pumpWidget(
          ShadcnApp(
            home: Stack(
              children: [
                Positioned(
                  left: 120,
                  top: 100,
                  child: _Probe(
                    child: ValueListenableBuilder<double>(
                      valueListenable: scale,
                      builder: (_, x, child) => Transform.scale(
                        scaleX: x,
                        scaleY: 2,
                        alignment: Alignment.topLeft,
                        child: child,
                      ),
                      child: CompositedTransformTarget(
                        link: link,
                        child: ValueListenableBuilder<double>(
                          valueListenable: width,
                          builder: (_, w, _) => SizedBox(
                            width: w,
                            height: 24,
                            child: const Text('target'),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  child: ValueListenableBuilder<int>(
                    valueListenable: label,
                    builder: (_, i, _) => Text('label $i'),
                  ),
                ),
              ],
            ),
          ),
        );
        await t.pumpAndSettle();
        final target = find.text('target'), body = find.text('body');
        var taps = 0;
        final entry = const PopoverOverlayHandler().show(
          context: t.element(target),
          layerLink: linked ? link : null,
          alignment: Alignment.topLeft,
          anchorAlignment: Alignment.bottomLeft,
          widthConstraint: mode,
          heightConstraint: mode,
          showDuration: Duration.zero,
          margin: const EdgeInsets.all(8),
          builder: (_) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(width: 160, height: 40, child: Text('body')),
          ),
        );
        await t.pumpAndSettle();
        Future<void> check(double w) async {
          final size = switch (mode) {
            PopoverConstraint.anchorFixedSize => Size(w, 48),
            PopoverConstraint.anchorMinSize => Size(w < 160 ? 160 : w, 48),
            PopoverConstraint.anchorMaxSize => Size(w > 160 ? 160 : w, 40),
            _ => const Size(160, 40),
          };
          expect(t.getSize(body), size);
          expect(t.getTopLeft(body), t.getBottomLeft(target));
          final before = taps;
          await t.tapAt(t.getBottomRight(body) - const Offset(2, 2));
          expect(taps, before + 1);
        }

        await check(120);
        await t.pumpAndSettle();
        final probe = t.renderObject<_ProbeRender>(find.byType(_Probe));
        final start = probe.layouts;
        for (var i = 1; i <= 30; i++) {
          label.value = i;
          await t.pump();
        }
        expect(probe.layouts, start);
        expect(t.binding.hasScheduledFrame, isFalse);
        width.value = 140;
        await t.pump();
        if (!linked) await t.pump();
        await check(210);
        scale.value = .75;
        await t.pumpAndSettle();
        await check(105);
        entry.remove();
        await t.pumpAndSettle();
        expect(t.binding.hasScheduledFrame, isFalse);
        expect(t.takeException(), isNull);
      });
    }
    for (final mode in [
      'rotate',
      'mirror',
      'horizontal',
      'vertical',
      'freeze',
    ]) {
      testWidgets('opposite local corner $linked $mode', (t) async {
        final link = LayerLink();
        final target = CompositedTransformTarget(
          link: link,
          child: const SizedBox(width: 80, height: 24, child: Text('target')),
        );
        await t.pumpWidget(
          ShadcnApp(
            home: Stack(
              children: [
                Positioned(
                  left: mode == 'vertical' ? 300 : 650,
                  top: mode == 'horizontal' ? 200 : 540,
                  child: mode == 'mirror'
                      ? Transform.flip(flipX: true, child: target)
                      : Transform.rotate(
                          angle: .30,
                          alignment: Alignment.topLeft,
                          child: target,
                        ),
                ),
              ],
            ),
          ),
        );
        await t.pumpAndSettle();
        final anchor = find.text('target'), body = find.text('body');
        final entry = const PopoverOverlayHandler().show(
          context: t.element(anchor),
          layerLink: linked ? link : null,
          follow: mode != 'freeze',
          alignment: Alignment.topLeft,
          anchorAlignment: Alignment.bottomLeft,
          showDuration: Duration.zero,
          margin: const EdgeInsets.all(8),
          builder: (_) =>
              const SizedBox(width: 160, height: 80, child: Text('body')),
        );
        await t.pumpAndSettle();
        final (actual, expected) = switch (mode) {
          'horizontal' => (t.getTopRight(body), t.getBottomRight(anchor)),
          'vertical' => (t.getBottomLeft(body), t.getTopLeft(anchor)),
          _ => (t.getBottomRight(body), t.getTopRight(anchor)),
        };
        expect((actual - expected).distance, lessThan(0.001));
        entry.remove();
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }
}
