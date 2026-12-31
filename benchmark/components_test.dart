// Run explicitly with flutter test --no-pub benchmark/components_test.dart.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import 'sample_series.dart';

void main() {
  testWidgets('component CPU baselines', (t) async {
    final baseline =
        jsonDecode(File('benchmark/baseline.json').readAsStringSync())
            as Map<String, dynamic>;
    final reference = (baseline['median_us'] as Map).cast<String, int>();
    final queries = baseline['queries'] as int;
    final validations = baseline['validations'] as int;
    final warmup = baseline['warmup'] as int;
    final count = baseline['samples'] as int;
    final metrics = <String, int>{};
    final readings = <String, List<int>>{};
    final deviations = <String, int>{};
    final spreads = <String, int>{};
    void measure(String name, void Function() batch) {
      for (var i = 0; i < warmup; i++) {
        batch();
      }
      final samples = List.generate(count, (_) {
        final clock = Stopwatch()..start();
        batch();
        return clock.elapsedMicroseconds;
      });
      final series = SampleSeries(samples, count: count);
      readings[name] = series.samples;
      metrics[name] = series.median;
      deviations[name] = series.medianAbsoluteDeviation;
      spreads[name] = series.interquartileRange;
    }

    const cols = 10;
    double checksum = 0;
    for (final rows in [16, 160]) {
      await t.pumpWidget(
        ShadcnApp(
          home: Center(
            child: Table(
              columnWidths: {
                for (int i = 0; i < cols; i++) i: const FixedTableSize(10),
              },
              rowHeights: {
                for (int i = 0; i < rows; i++) i: const FixedTableSize(3),
              },
              rows: List.generate(
                rows,
                (_) => TableRow(
                  cells: List.generate(
                    cols,
                    (_) => const TableCell(child: SizedBox()),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final layout = t.renderObject<RenderTableLayout>(
        find.byType(RawTableLayout),
      );
      measure('offset_$rows', () {
        var sum = 0.0;
        for (var i = 0; i < queries; i++) {
          final p = layout.getOffset(i % cols, i % rows);
          sum += p.dx + p.dy;
        }
        checksum = sum;
      });
      expect(checksum, queries * (45 + 1.5 * (rows - 1)));
    }
    // A relative guard avoids absolute timings tied to one machine.
    expect(metrics['offset_160']!, lessThan(metrics['offset_16']! * 4));

    final c = FormController();
    addTearDown(c.dispose);
    await t.pumpWidget(
      ShadcnApp(
        home: Form(
          controller: c,
          child: Column(
            children: [
              const Text('submit'),
              for (int i = 0; i < 8; i++)
                FormEntry<String>(
                  key: FormKey<String>('field$i'),
                  validator: const NotEmptyValidator(),
                  child: const TextField(initialValue: 'abc'),
                ),
            ],
          ),
        ),
      ),
    );
    final context = t.element(find.text('submit'));
    expect(c.values.length, 8);
    measure('validate_8', () {
      for (var i = 0; i < validations; i++) {
        c.revalidate(context, FormValidationMode.submitted);
      }
    });
    expect(c.values.length, 8);
    // Wall time is hardware-dependent. CI checks scaling, while an optional
    // same-machine run can also enforce a wall-time budget.
    final ratios = {
      for (final m in metrics.entries) m.key: m.value / reference[m.key]!,
    };
    final data = {
      'environment': Platform.version,
      'median_us': metrics,
      'samples_us': readings,
      'mad_us': deviations,
      'iqr_us': spreads,
      'relative_to_reference': ratios,
    };

    stdout.writeln('SHADCN_BENCHMARK ${jsonEncode(data)}');
    if (const bool.fromEnvironment('SHADCN_SAME_MACHINE')) {
      for (final m in ratios.entries) {
        expect(m.value, lessThanOrEqualTo(1.5), reason: m.key);
      }
    }
    await t.pumpWidget(const SizedBox());
  });
}
