import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import '../benchmark/scroll_path.dart';

void main() {
  testWidgets(
    'captures actual row jumps independently of the live controller',
    (t) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await t.pumpWidget(
        ShadcnApp(
          home: ListView.builder(
            controller: controller,
            itemCount: 10000,
            itemExtent: 48,
            itemBuilder: (_, i) => Text('row $i'),
          ),
        ),
      );
      final samples = [controller.position.copyWith()];
      for (final offset in [4800.0, 9600.0]) {
        controller.jumpTo(offset);
        await t.pump();
        samples.add(controller.position.copyWith());
      }
      expect(find.text('row 200').hitTestable(), findsOneWidget);
      void check(List<ScrollMetrics> path) => verifyScrollPath(
        path,
        viewport: 600,
        expected: const [
          (offset: 0, length: 480000),
          (offset: 4800, length: 480000),
          (offset: 9600, length: 480000),
        ],
      );
      check(samples);
      for (final bad in [
        samples.sublist(1),
        samples.reversed.toList(),
        [...samples]..[1] = samples.first,
        [...samples]..[1] = samples[1].copyWith(pixels: double.nan),
        [...samples]..[1] = samples[1].copyWith(minScrollExtent: -1),
        [...samples]..[1] = samples[1].copyWith(maxScrollExtent: 4000),
        [...samples]
          ..[1] = samples[1].copyWith(
            viewportDimension: 48,
            maxScrollExtent: 479952,
          ),
      ]) {
        expect(() => check(bad), throwsStateError);
      }
    },
  );

  test('rejects a missing path and an invalid viewport', () {
    expect(
      () => verifyScrollPath([], viewport: 600, expected: []),
      throwsStateError,
    );
    for (final height in [0.0, -1.0, double.infinity]) {
      final sample = FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 960 - height,
        pixels: 0,
        viewportDimension: height,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 1,
      );
      expect(
        () => verifyScrollPath(
          [sample],
          viewport: height,
          expected: const [(offset: 0, length: 960)],
        ),
        throwsStateError,
      );
    }
  });
}
