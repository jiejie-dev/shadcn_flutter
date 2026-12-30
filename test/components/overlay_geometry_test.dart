import 'package:flutter/rendering.dart' hide RenderStack;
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

class _LayoutProbe extends MultiChildRenderObjectWidget {
  const _LayoutProbe({required super.children});
  @override
  _CountingStack createRenderObject(BuildContext context) => _CountingStack();
}

class _CountingStack extends RenderStack {
  _CountingStack()
    : super(alignment: Alignment.topLeft, textDirection: TextDirection.ltr);
  int layouts = 0;
  @override
  void performLayout() {
    layouts++;
    super.performLayout();
  }
}

void main() {
  testWidgets('frozen popover respects later manual placement', (t) async {
    await t.pumpWidget(const ShadcnApp(home: Center(child: Text('anchor'))));
    await t.pumpAndSettle();
    final key = GlobalKey<PopoverOverlayWidgetState>();
    final entry = const PopoverOverlayHandler().show(
      context: t.element(find.text('anchor')),
      key: key,
      follow: false,
      alignment: Alignment.topLeft,
      showDuration: Duration.zero,
      builder: (_) => const Text('panel'),
    );
    await t.pumpAndSettle();
    const point = Offset(120, 165);
    key.currentState!.position = point;
    await t.pump();
    expect(t.getTopLeft(find.text('panel')), point);
    entry.remove();
    await t.pumpAndSettle();
  });

  for (final linked in [false, true]) {
    for (final constraint in [
      PopoverConstraint.anchorFixedSize,
      PopoverConstraint.anchorMaxSize,
      PopoverConstraint.anchorMinSize,
      PopoverConstraint.flexible,
    ]) {
      for (final tight in [false, true]) {
        final size = tight ? 'tight ' : '';
        testWidgets('skip ${size}clean parent layouts $linked $constraint', (
          t,
        ) async {
          final label = ValueNotifier(0);
          final width = ValueNotifier(80.0);
          addTearDown(label.dispose);
          addTearDown(width.dispose);
          final link = LayerLink();
          await t.pumpWidget(
            ShadcnApp(
              home: _LayoutProbe(
                children: [
                  Positioned(
                    left: 140,
                    top: 140,
                    width: tight ? 240 : null,
                    height: tight ? 62 : null,
                    child: _LayoutProbe(
                      children: [
                        CompositedTransformTarget(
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
                        const SizedBox(width: 10, height: 10),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 10,
                    top: 10,
                    child: SizedBox(
                      width: 100,
                      height: 30,
                      child: ValueListenableBuilder<int>(
                        valueListenable: label,
                        builder: (_, i, _) => Text('label $i'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          await t.pumpAndSettle();
          final entry = const PopoverOverlayHandler().show(
            context: t.element(find.text('target')),
            layerLink: linked ? link : null,
            alignment: Alignment.topLeft,
            anchorAlignment: Alignment.bottomLeft,
            widthConstraint: constraint,
            showDuration: Duration.zero,
            builder: (_) =>
                const SizedBox(width: 160, height: 80, child: Text('body')),
          );
          await t.pumpAndSettle();
          List<int> counts() => t
              .renderObjectList<_CountingStack>(find.byType(_LayoutProbe))
              .map((o) => o.layouts)
              .toList();
          final start = counts();
          expect(start, hasLength(2));
          for (var i = 1; i <= 30; i++) {
            label.value = i;
            await t.pump();
          }
          expect(counts(), start);
          expect(t.binding.hasScheduledFrame, isFalse);
          width.value = 200;
          await t.pump();
          final expand =
              constraint == PopoverConstraint.anchorFixedSize ||
              constraint == PopoverConstraint.anchorMinSize;
          expect(t.getSize(find.text('body')).width, expand ? 200 : 160);
          entry.remove();
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        });
      }
    }
  }
  for (final linked in [true, false]) {
    testWidgets('anchor inherits changing tight width $linked', (t) async {
      final width = ValueNotifier(90.0);
      addTearDown(width.dispose);
      final link = LayerLink();
      Widget scene = ValueListenableBuilder<double>(
        valueListenable: width,
        builder: (_, w, child) => SizedBox(width: w, height: 24, child: child),
        child: CompositedTransformTarget(
          link: link,
          child: const SizedBox.expand(child: Text('target')),
        ),
      );
      for (var i = 0; i < 10; i++) {
        scene = SizedBox(
          width: 280,
          height: 60,
          child: Align(alignment: Alignment.topLeft, child: scene),
        );
      }
      await t.pumpWidget(ShadcnApp(home: Center(child: scene)));
      await t.pumpAndSettle();
      final entry = const PopoverOverlayHandler().show(
        context: t.element(find.text('target')),
        layerLink: linked ? link : null,
        alignment: Alignment.topLeft,
        anchorAlignment: Alignment.bottomLeft,
        widthConstraint: PopoverConstraint.anchorFixedSize,
        showDuration: Duration.zero,
        builder: (_) => const SizedBox(height: 24, child: Text('panel')),
      );
      await t.pumpAndSettle();
      for (final w in [180.0, 90.0]) {
        width.value = w;
        await t.pump();
        expect(t.getSize(find.text('panel')).width, w);
        expect(
          t.getTopLeft(find.text('panel')),
          t.getBottomLeft(find.text('target')),
        );
      }
      entry.remove();
      await t.pumpAndSettle();
    });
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
        await check(210);
        scale.value = .75;
        await t.pump();
        await check(105);
        scale.value = 2;
        await t.pump();
        await check(280);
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
