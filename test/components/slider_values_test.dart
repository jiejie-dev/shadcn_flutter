import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

void main() {
  late List<SliderValue> changes, starts, ends;
  setUp(() {
    changes = [];
    starts = [];
    ends = [];
  });

  Widget page(
    SliderValue value, {
    double min = 0,
    double max = 1,
    int? divisions,
    double? step,
    bool enabled = true,
  }) => ShadcnApp(
    home: Center(
      child: SizedBox(
        width: 400,
        child: Slider(
          min: min,
          max: max,
          divisions: divisions,
          enabled: enabled,
          value: value,
          increaseStep: step,
          decreaseStep: step,
          onChangeStart: starts.add,
          onChanged: changes.add,
          onChangeEnd: ends.add,
        ),
      ),
    ),
  );
  List<Semantics> thumbs(WidgetTester t) => t
      .widgetList<Semantics>(find.byType(Semantics))
      .where((s) => s.properties.slider == true)
      .toList();
  void check(SliderValue expected) {
    expect(starts, [expected]);
    expect(changes, [expected]);
    expect(ends, [expected]);
  }

  for (final left in [true, false]) {
    testWidgets(
      'semantic action clamps ${left ? 'lower' : 'upper'} bound at peer',
      (t) async {
        await t.pumpWidget(page(const SliderValue.ranged(.4, .5), step: .2));
        final nodes = thumbs(t);
        expect(nodes, hasLength(2));
        if (left) {
          expect(nodes.first.properties.increasedValue, '0.5');
          nodes.first.properties.onIncrease!();
          check(const SliderValue.ranged(.5, .5));
        } else {
          expect(nodes.last.properties.decreasedValue, '0.4');
          nodes.last.properties.onDecrease!();
          check(const SliderValue.ranged(.4, .4));
        }
        await t.pumpAndSettle();
      },
    );
    testWidgets('keyboard cannot move ${left ? 'lower' : 'upper'} past peer', (
      t,
    ) async {
      await t.pumpWidget(
        page(const SliderValue.ranged(-1, 0), min: -2, max: 2, step: .5),
      );
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await t.pump();
      if (!left) {
        await t.sendKeyEvent(LogicalKeyboardKey.tab);
        await t.pump();
      }
      await t.sendKeyEvent(
        left ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft,
      );
      check(
        left
            ? const SliderValue.ranged(0, 0)
            : const SliderValue.ranged(-1, -1),
      );
      await t.pumpAndSettle();
    });
  }
  testWidgets('announced single step equals callback on fractional grid', (
    t,
  ) async {
    await t.pumpWidget(
      page(const SliderValue.single(0), max: 1.5, divisions: 3),
    );
    final p = thumbs(t).single.properties;
    expect(p.increasedValue, '0.5');
    p.onIncrease!();
    check(const SliderValue.single(.5));
    await t.pumpAndSettle();
  });
  testWidgets('fractional step with negative minimum and explicit step', (
    t,
  ) async {
    await t.pumpWidget(
      page(
        const SliderValue.ranged(-1.25, .25),
        min: -1.25,
        max: .25,
        divisions: 3,
        step: 1 / 3,
      ),
    );
    final p = thumbs(t).first.properties;
    expect(p.increasedValue, '-0.75');
    p.onIncrease!();
    check(const SliderValue.ranged(-.75, .25));
    await t.pumpAndSettle();
  });
  testWidgets('range tap maps both values into domain', (t) async {
    await t.pumpWidget(
      page(const SliderValue.ranged(10, 30), min: 10, max: 30, divisions: 4),
    );
    await t.tapAt(t.getCenter(find.byType(Slider)) - const Offset(100, 0));
    check(const SliderValue.ranged(15, 30));
    await t.pumpAndSettle();
  });
  testWidgets('drag preserves ordering and ends on same grid as change', (
    t,
  ) async {
    await t.pumpWidget(
      page(const SliderValue.ranged(.5, 1), max: 1.5, divisions: 3),
    );
    final g = await t.startGesture(
      t.getCenter(find.byType(Slider)) - const Offset(65, 0),
    );
    await g.moveBy(const Offset(22, 0));
    await g.moveBy(const Offset(200, 0));
    await g.up();
    await t.pumpAndSettle();
    expect(changes.last, const SliderValue.ranged(1, 1));
    expect(ends.single, changes.last);
    expect(starts.single, const SliderValue.ranged(.5, 1));
  });
  testWidgets('bounds update with same external value and degenerate range', (
    t,
  ) async {
    await t.pumpWidget(page(const SliderValue.single(1)));
    await t.pumpWidget(
      page(const SliderValue.single(1), min: -1, max: 3, divisions: 4),
    );
    expect(thumbs(t).single.properties.value, '1');
    expect(thumbs(t).single.properties.increasedValue, '2');
    await t.pumpWidget(
      page(const SliderValue.single(1), min: 1, max: 1, divisions: 4),
    );
    await t.pumpAndSettle();
    expect(thumbs(t).single.properties.value, '1');
    await t.tap(find.byType(Slider));
    expect(changes, isEmpty);
    expect(t.takeException(), isNull);
  });
  testWidgets('disabled slider has no adjustment actions', (t) async {
    await t.pumpWidget(page(const SliderValue.ranged(.2, .8), enabled: false));
    for (final thumb in thumbs(t)) {
      expect(thumb.properties.onIncrease, isNull);
      expect(thumb.properties.onDecrease, isNull);
    }
    await t.tap(find.byType(Slider));
    expect(changes, isEmpty);
  });
}
