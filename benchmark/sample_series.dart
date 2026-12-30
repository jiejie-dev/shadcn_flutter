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
    return SampleSeries._(samples, ordered[count ~/ 2]);
  }

  const SampleSeries._(this.samples, this.median);

  /// Measured durations in microseconds.
  final List<int> samples;

  /// The middle value of the measured durations in microseconds.
  final int median;
}
