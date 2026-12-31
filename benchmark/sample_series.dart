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
    // Nearest ranks ceil(n/4) and ceil(3n/4), with zero-based indices.
    // For odd n the indices are symmetric about the median.
    final lower = count ~/ 4;
    final iqr = ordered[count - 1 - lower] - ordered[lower];
    return SampleSeries._(samples, median, deviations[count ~/ 2], iqr);
  }

  const SampleSeries._(
    this.samples,
    this.median,
    this.medianAbsoluteDeviation,
    this.interquartileRange,
  );

  /// Measured durations in microseconds.
  final List<int> samples;

  /// The middle value of the measured durations in microseconds.
  final int median;

  /// Typical deviation in microseconds. A single slow sample does not
  /// dominate this statistic. Zero is valid when most samples coincide.
  final int medianAbsoluteDeviation;

  /// Difference between the 75th and 25th percentile in microseconds.
  /// Captures asymmetric variation even when repeated values make MAD zero.
  final int interquartileRange;
}
