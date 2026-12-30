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
    test('measures dispersion after warmup in microseconds', () {
      final series = SampleSeries(measurements, count: 5, warmup: 2);
      expect(series.medianAbsoluteDeviation, 12);
      expect(series.samples, [35, 19, 23, 60, 11]);
    });
    test('distinguishes repeated values from a noisy distribution', () {
      final stable = SampleSeries([4, 4, 4, 5, 9000], count: 5);
      final noisy = SampleSeries([1, 6, 2, 4, 9000], count: 5);
      expect(stable.median, noisy.median);
      expect(stable.medianAbsoluteDeviation, 0);
      expect(noisy.medianAbsoluteDeviation, 2);
    });
    test('supports microbenchmark sample counts and isolated outliers', () {
      final series = SampleSeries([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        99999,
      ], count: 11);
      expect(series.median, 6);
      expect(series.medianAbsoluteDeviation, 3);
      expect(SampleSeries([12], count: 1).medianAbsoluteDeviation, 0);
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
