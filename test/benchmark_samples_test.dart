import 'package:flutter_test/flutter_test.dart';

import '../benchmark/sample_series.dart';

void main() {
  group('benchmark samples', () {
    late List<int> measurements;
    setUpAll(() => measurements = [999, 999, 35, 19, 23, 60, 11]);
    tearDownAll(() => expect(measurements, [999, 999, 35, 19, 23, 60, 11]));

    test('excludes warmups without reordering or mutating input', () {
      final data = SampleSeries(measurements, count: 5, warmup: 2);
      expect(data.median, 23);
      expect(data.samples, [35, 19, 23, 60, 11]);
      expect(() => data.samples.sort(), throwsUnsupportedError);
    });
    test('captures an independent snapshot', () {
      final raw = [3, 2, 3];
      final data = SampleSeries(raw, count: 3);
      raw.clear();
      expect(data.samples, [3, 2, 3]);
      expect(data.median, 3);
    });
    test('rejects missing or surplus readings', () {
      for (final warmup in [1, 3]) {
        expect(
          () => SampleSeries(measurements, count: 5, warmup: warmup),
          throwsStateError,
        );
      }
    });
    test('rejects invalid configuration', () {
      for (final count in [-1, 0, 4]) {
        expect(
          () => SampleSeries(measurements, count: count),
          throwsArgumentError,
        );
      }
      expect(
        () => SampleSeries(measurements, count: 5, warmup: -1),
        throwsArgumentError,
      );
    });
    test('checks each measured sample, including outliers', () {
      for (final value in [-1, 0]) {
        expect(() => SampleSeries([4, 5, value], count: 3), throwsStateError);
      }
    });
  });
}
