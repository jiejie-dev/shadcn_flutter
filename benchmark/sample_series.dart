/// One metric in execution order, excluding the warm-up iterations.
class SampleSeries {
  /// Keeps the original order for offline inspection of cold or noisy samples.
  factory SampleSeries(
    List<int> readings, {
    required int count,
    int warmup = 0,
  }) {
    if (count <= 0 || count.isEven || warmup < 0) {
      throw ArgumentError(
        'Expected an odd sample count and nonnegative warmup',
      );
    }
    if (readings.length != count + warmup) {
      throw StateError(
        'Expected ${count + warmup} readings, got ${readings.length}',
      );
    }
    final samples = List<int>.unmodifiable(readings.skip(warmup));
    final ordered = samples.toList()..sort();
    if (ordered.first <= 0) {
      throw StateError('Nonpositive benchmark measurement');
    }
    final median = ordered[count ~/ 2];
    final deviations = [for (final sample in samples) (sample - median).abs()]
      ..sort();
    return SampleSeries._(samples, median, deviations[count ~/ 2]);
  }

  const SampleSeries._(this.samples, this.median, this.medianAbsoluteDeviation);

  /// Measured durations in microseconds.
  final List<int> samples;

  /// The middle value of the measured durations in microseconds.
  final int median;

  /// Typical deviation in microseconds. A single slow sample does not
  /// dominate this statistic. Zero is valid when most samples coincide.
  final int medianAbsoluteDeviation;
}
