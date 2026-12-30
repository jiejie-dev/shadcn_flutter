import 'package:shadcn_flutter/shadcn_flutter.dart' show ScrollMetrics;

/// Checks immutable, post-layout snapshots after timing the workload.
///
/// A successful jump alone does not prove that the requested rows existed:
/// jumpTo can temporarily put the position outside the scrollable content.
void verifyScrollPath(
  List<ScrollMetrics> snapshots, {
  required double viewport,
  required List<({double offset, double length})> expected,
}) {
  if (!viewport.isFinite ||
      viewport <= 0 ||
      expected.isEmpty ||
      snapshots.length != expected.length) {
    throw StateError('Missing scroll samples or invalid viewport');
  }
  for (final (i, sample) in snapshots.indexed) {
    final target = expected[i];
    final end = target.length - viewport;
    if (!sample.hasPixels ||
        !sample.hasContentDimensions ||
        !sample.hasViewportDimension ||
        !sample.pixels.isFinite ||
        !sample.maxScrollExtent.isFinite ||
        !sample.viewportDimension.isFinite ||
        sample.viewportDimension != viewport ||
        sample.minScrollExtent != 0 ||
        sample.maxScrollExtent != end ||
        sample.outOfRange ||
        sample.pixels != target.offset) {
      throw StateError(
        'Invalid scroll sample $i, expected $target at viewport $viewport',
      );
    }
  }
}
