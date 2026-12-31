// CPU cost of widget workloads in flutter_test, not raster or device frame times.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart';

import 'anchor_workload.dart';
import 'sample_series.dart';
import 'scroll_path.dart';

class _Field extends StatefulWidget {
  const _Field();
  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> with FormValueSupplier<String, _Field> {
  @override
  void initState() {
    super.initState();
    formValue = 'abc';
  }

  @override
  void didReplaceFormValue(String value) {
    formValue = value;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Text extends TextEditingController {
  bool get listening => hasListeners;
}

class _Focus extends FocusNode {
  bool get listening => hasListeners;
}

void main() {
  testWidgets(
    'layout, dependent fields, scrolling, overlays, input and animation workloads',
    (t) async {
      final config =
          jsonDecode(File('benchmark/workloads.json').readAsStringSync())
              as Map<String, dynamic>;
      final warmup = config['warmup'] as int;
      final count = config['samples'] as int;
      final reference = (config['median_us'] as Map).cast<String, int>();
      final runs = {
        ...config['large_form_samples_us'] as Map,
        ...config['cancellation_samples_us'] as Map,
      };
      for (final phase in ['mount', 'dependents', 'dispose', 'cancel']) {
        for (final size in [1000, 5000]) {
          final key = '${phase}_$size';
          final values = List<int>.from(runs[key] as List)..sort();
          expect(values, hasLength(5));
          expect(values.first, greaterThan(0));
          expect(reference[key], values[2], reason: key);
        }
      }
      for (final name in [
        'slider_steps_100',
        'reuse_1000',
        'reuse_correction_100',
        'popover_lifecycle',
        'anchor_transform_30',
      ]) {
        final values = List<int>.from(config['${name}_samples_us'] as List)
          ..sort();
        expect(values, hasLength(5));
        expect(values.first, greaterThan(0));
        expect(reference[name], values[2], reason: name);
      }
      final samples = <String, List<int>>{};
      Future<void> measure(String name, Future<void> Function() work) async {
        final timer = Stopwatch()..start();
        await work();
        (samples[name] ??= []).add(timer.elapsedMicroseconds);
      }

      Future<void> clear() async {
        await t.pumpWidget(const SizedBox());
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }

      for (int iteration = 0; iteration < warmup + count; iteration++) {
        for (final size in [100, 500, 1000, 5000]) {
          final c = FormController();
          int notifications = 0;
          c.addListener(() => notifications++);
          const source = FormKey<String>('source');
          int calls = 0;
          Future<ValidationResult?>? gate;
          final validator = ValidatorBuilder<String>((_) {
            calls++;
            return gate;
          }, dependencies: const [source]);
          var sharing = false;
          final origin = ValidatorBuilder<String>((_) {
            calls++;
            return sharing ? null : gate;
          }, dependencies: const [source]);
          final page = ShadcnApp(
            home: Form(
              controller: c,
              child: Column(
                children: [
                  const FormEntry<String>(key: source, child: _Field()),
                  for (int i = 1; i < size; i++)
                    FormEntry<String>(
                      key: FormKey<String>('f$i'),
                      validator: size == 100 && i == 1 ? origin : validator,
                      child: const _Field(),
                    ),
                ],
              ),
            ),
          );
          await measure('mount_$size', () async {
            await t.pumpWidget(page);
          });
          expect(c.values.length, size);
          expect(notifications, 1);
          final field = t.state<_FieldState>(find.byType(_Field).first);
          calls = 0;
          await measure('dependents_$size', () async {
            field.formValue = 'new';
            await t.pump();
          });
          expect(calls, size - 1);
          expect(notifications, 2);
          if (size >= 1000) {
            final other = t.state<_FieldState>(find.byType(_Field).at(1));
            final request = Completer<ValidationResult?>();
            if (!other.mounted) fail('The edited field was unmounted');
            gate = request.future;
            final pending = Future<SubmissionResult>.value(
              other.context.submitForm(),
            );
            gate = null;
            await t.pump();
            expect(c.errors, hasLength(size - 1));
            final beforeCancel = notifications;
            SubmissionResult? result;
            pending.then((value) => result = value);
            await measure('cancel_$size', () async {
              other.formValue = 'edited';
              await t.pump();
            });
            expect(result?.cancelled, isTrue);
            expect(c.errors, isEmpty);
            expect(notifications, beforeCancel + 1);
            request.complete(null);
            await t.pumpAndSettle();
            expect(c.errors, isEmpty);
          }
          if (size == 100) {
            // All sibling validators borrow f1's outstanding check. Only f1
            // may consume its correction, followed by one validation pass.
            const key = FormKey<String>('f1');
            final request = Completer<ValidationResult?>();
            gate = request.future;
            if (!field.mounted) fail('The source field was unmounted');
            c.revalidate(field.context, FormValidationMode.changed);
            await t.pump();
            gate = c.getError(key) as Future<ValidationResult?>;
            calls = 0;
            sharing = true;
            SubmissionResult? completed;
            await measure('reuse_correction_100', () async {
              final pending = field.context.submitForm();
              Future.value(pending).then((v) => completed = v);
              gate = null;
              request.complete(
                const ReplaceResult<String>(
                  'fixed',
                  state: FormValidationMode.changed,
                ),
              );
              await t.pumpAndSettle();
            });
            expect(completed?.cancelled, isFalse);
            expect(completed?.values[key], 'fixed');
            expect(c.values.values.where((v) => v == 'fixed'), hasLength(1));
            expect(c.errors, isEmpty);
            expect(calls, 2 * (size - 1));
          }
          if (size == 1000) {
            final request = Completer<ValidationResult?>();
            gate = request.future;
            if (!field.mounted) fail('The source field was unmounted');
            c.revalidate(field.context, FormValidationMode.changed);
            await t.pump();
            gate =
                c.getError(const FormKey<String>('f1'))
                    as Future<ValidationResult?>;
            SubmissionResult? completed;
            calls = 0;
            await measure('reuse_1000', () async {
              final pending = field.context.submitForm();
              expect(identical(pending, field.context.submitForm()), isTrue);
              Future.value(pending).then((v) => completed = v);
              request.complete(null);
              await t.pumpAndSettle();
            });
            expect(completed?.cancelled, isFalse);
            expect(c.errors, isEmpty);
            expect(calls, size - 1);
            gate = null;
          }
          final beforeDispose = notifications;
          await measure('dispose_$size', clear);
          expect(notifications, beforeDispose + 1);
          expect(c.values, isEmpty);
          expect(c.validities, isEmpty);
          c.dispose();
        }

        // Repeated accessibility actions share one frame. Each callback must
        // observe its own value in the form, with one batched notification.
        final slider = SliderController(const SliderValue.single(.5));
        final form = FormController();
        const volume = FormKey<SliderValue>('volume');
        int ends = 0, updates = 0, mismatches = 0;
        final stepped = <double>[];
        form.addListener(() => updates++);
        await t.pumpWidget(
          ShadcnApp(
            home: Form(
              controller: form,
              child: FormEntry<SliderValue>(
                key: volume,
                child: Center(
                  child: ControlledSlider(
                    controller: slider,
                    divisions: 100,
                    onChangeEnd: (value) {
                      ends++;
                      stepped.add(value.value);
                      if (form.getValue(volume) != value ||
                          slider.value != value) {
                        mismatches++;
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        final thumb = t
            .widgetList<Semantics>(find.byType(Semantics))
            .firstWhere((s) => s.properties.slider == true)
            .properties;
        updates = 0;
        await measure('slider_steps_100', () async {
          for (int i = 0; i < 25; i++) {
            thumb.onIncrease!();
            thumb.onIncrease!();
            thumb.onDecrease!();
            thumb.onDecrease!();
          }
          await t.pump();
        });
        expect(ends, 100);
        // A stale thumb may still finish at .5 with the right callback count.
        expect(stepped, [
          for (int i = 0; i < 25; i++) ...[.51, .52, .51, .5],
        ]);
        expect(mismatches, 0);
        expect(updates, 1);
        expect(slider.value, const SliderValue.single(.5));
        await clear();
        form.dispose();
        slider.dispose();

        final scroll = ScrollController();
        Widget table(int rows) => ShadcnApp(
          home: SingleChildScrollView(
            controller: scroll,
            child: Table(
              columnWidths: {
                for (int i = 0; i < 6; i++) i: const FixedTableSize(80),
              },
              rowHeights: {
                for (int i = 0; i < rows; i++) i: const FixedTableSize(20),
              },
              rows: List.generate(
                rows,
                (_) => TableRow(
                  cells: List.generate(
                    6,
                    (_) => const TableCell(child: SizedBox()),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.pumpWidget(table(48));
        final viewport = t.view.physicalSize.height / t.view.devicePixelRatio;
        final tablePath = [scroll.position.copyWith()];
        await measure('table_resize_scroll', () async {
          await t.pumpWidget(table(72));
          scroll.jumpTo(400);
          await t.pump();
          tablePath.add(scroll.position.copyWith());
          await t.pumpWidget(table(48));
        });
        verifyScrollPath(
          tablePath,
          viewport: viewport,
          expected: const [
            (offset: 0, length: 960),
            (offset: 400, length: 1440),
          ],
        );
        expect(
          t
              .renderObject<RenderTableLayout>(find.byType(RawTableLayout))
              .getOffset(6, 48),
          const Offset(480, 960),
        );
        await clear();
        scroll.dispose();

        final list = ScrollController();
        final listPath = <ScrollMetrics>[];
        int built = 0;
        await measure('list_10000', () async {
          await t.pumpWidget(
            ShadcnApp(
              home: ListView.builder(
                controller: list,
                itemCount: 10000,
                itemExtent: 48,
                itemBuilder: (_, i) {
                  built++;
                  return Checkbox(
                    state: CheckboxState.unchecked,
                    onChanged: (_) {},
                    trailing: Text('row $i'),
                  );
                },
              ),
            ),
          );
          listPath.add(list.position.copyWith());
          for (int i = 1; i <= 5; i++) {
            list.jumpTo(i * 4800);
            await t.pump();
            listPath.add(list.position.copyWith());
          }
        });
        verifyScrollPath(
          listPath,
          viewport: viewport,
          expected: [
            for (int row = 0; row <= 500; row += 100)
              (offset: row * 48.0, length: 480000.0),
          ],
        );
        expect(find.text('row 500').hitTestable(), findsOneWidget);
        expect(built, inInclusiveRange(60, 300));
        await clear();
        list.dispose();

        final text = _Text();
        final focus = _Focus();
        Widget input(bool clear) => ShadcnApp(
          home: Center(
            child: TextField(
              controller: text,
              focusNode: focus,
              features: clear ? const [InputFeature.clear()] : const [],
            ),
          ),
        );
        await t.pumpWidget(input(false));
        await measure('ime_20', () async {
          for (int i = 1; i <= 20; i++) {
            final value = '文字$i';
            text.value = TextEditingValue(
              text: value,
              selection: TextSelection.collapsed(offset: value.length),
              composing: TextRange(start: 0, end: value.length),
            );
            await t.pumpWidget(input(i.isOdd));
          }
        });
        expect(text.text, '文字20');
        await clear();
        expect([text.listening, focus.listening], everyElement(isFalse));
        focus.dispose();
        text.dispose();

        await t.pumpWidget(
          ShadcnApp(
            home: Scaffold(
              child: Center(
                child: Select<int>(
                  value: 1,
                  onChanged: (_) {},
                  itemBuilder: (_, _) => const Text('anchor'),
                  popup: (_) => const Text('popup'),
                ),
              ),
            ),
          ),
        );
        final context = t.element(find.text('anchor'));
        await measure('overlay_cycle', () async {
          final toast = showToast(
            context: context,
            showDuration: const Duration(hours: 1),
            builder: (_, _) => const Text('message'),
          );
          await t.pumpAndSettle();
          toast.close();
          await t.pumpAndSettle();
          expect(toast.isShowing, isFalse);
          final done = showDialog<void>(
            context: context,
            builder: (_) => const Text('dialog'),
          );
          await t.pumpAndSettle();
          Navigator.of(t.element(find.text('dialog'))).pop();
          await t.pumpAndSettle();
          await done;
          await t.tap(find.text('anchor'));
          await t.pumpAndSettle();
          expect(find.text('popup'), findsOneWidget);
          await t.tapAt(const Offset(4, 4));
          await t.pumpAndSettle();
        });
        expect(find.text('popup'), findsNothing);
        expect(find.text('message'), findsNothing);
        expect(find.text('dialog'), findsNothing);
        // Drive the real popover handler, including exits that never animate.
        final controller = PopoverController();
        await measure('popover_lifecycle', () async {
          final results = <int?>[];
          for (final mode in [
            'beforeBuild',
            'immediate',
            'result',
            'animated',
          ]) {
            controller
                .show<int>(
                  context: context,
                  alignment: Alignment.topLeft,
                  handler: const PopoverOverlayHandler(),
                  builder: (_) => const Text('popover'),
                )
                .then(results.add);
            final handle = controller.openPopovers.single;
            if (mode != 'beforeBuild') {
              await t.pumpAndSettle();
              expect(find.text('popover'), findsOneWidget);
            }
            if (mode == 'result') {
              handle.currentState!.closeWithResult(42);
              handle.close(true);
            } else {
              controller.close(mode == 'immediate');
            }
            await t.pumpAndSettle();
            expect(handle.entry.isCompleted, isTrue);
            expect(handle.entry.isAnimationCompleted, isTrue);
            expect(find.text('popover'), findsNothing);
          }
          expect(results, [null, null, 42, null]);
          expect(controller.openPopovers, isEmpty);
        });
        controller.dispose();
        await clear();

        (samples['anchor_transform_30'] ??= []).add(
          await measureAnchorFrames(t),
        );
        await clear();

        for (final hz in [60, 120]) {
          Widget row(bool on) => ShadcnApp(
            home: Center(
              child: Row(
                children: [
                  for (int i = 0; i < 8; i++)
                    Switch(value: on, onChanged: (_) {}),
                ],
              ),
            ),
          );
          await t.pumpWidget(row(false));
          await t.pumpAndSettle();
          await t.pumpWidget(row(true));
          await measure('animation_${hz}hz', () async {
            for (int i = 0; i < hz ~/ 5; i++) {
              await t.pump(Duration(microseconds: (1000000 / hz).round()));
            }
          });
          await clear();
        }
      }
      final medians = <String, int>{};
      final readings = <String, List<int>>{};
      final deviations = <String, int>{};
      final spreads = <String, int>{};
      for (final entry in samples.entries) {
        final series = SampleSeries(entry.value, warmup: warmup, count: count);
        readings[entry.key] = series.samples;
        medians[entry.key] = series.median;
        deviations[entry.key] = series.medianAbsoluteDeviation;
        spreads[entry.key] = series.interquartileRange;
      }
      expect(medians.keys, unorderedEquals(reference.keys));
      final ratios = {
        for (final m in medians.entries) m.key: m.value / reference[m.key]!,
      };
      final data = {
        'environment': Platform.version,
        'median_us': medians,
        'samples_us': readings,
        'mad_us': deviations,
        'iqr_us': spreads,
        'relative_to_reference': ratios,
      };
      stdout.writeln('SHADCN_WORKLOADS ${jsonEncode(data)}');
      // Compare growth for a 5x increase, not absolute CI runner speed.
      for (final phase in ['mount', 'dependents', 'dispose']) {
        expect(
          medians['${phase}_500']!,
          lessThan(15 * medians['${phase}_100']!),
          reason: phase,
        );
        // The root performance runner checks 5000/1000 growth over
        // consecutive runs alongside the per-workload time budgets.
      }
      if (const bool.fromEnvironment('SHADCN_SAME_MACHINE')) {
        for (final ratio in ratios.entries) {
          expect(ratio.value, lessThanOrEqualTo(1.5), reason: ratio.key);
        }
      }
    },
  );
}
