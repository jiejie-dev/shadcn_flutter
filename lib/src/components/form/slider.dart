import 'dart:math';
import 'dart:ui';

import 'package:flutter/gestures.dart' as gestures;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' as widgets;
import 'package:intl/intl.dart' show NumberFormat;

import '../../../shadcn_flutter.dart';
import 'replacement_normalizer.dart';

/// Reactive controller for managing slider state with value operations.
///
/// Extends [ValueNotifier] to provide state management for slider widgets
/// using [SliderValue] objects that support both single and range slider
/// configurations. Enables programmatic slider value changes and provides
/// convenient methods for common slider operations.
///
/// The controller manages [SliderValue] objects which can represent either
/// single values or dual-thumb range values, providing unified state management
/// for different slider types.
///
/// Example:
/// ```dart
/// final controller = SliderController(SliderValue.single(0.5));
///
/// // React to changes
/// controller.addListener(() {
///   print('Slider value: ${controller.value}');
/// });
///
/// // Programmatic control
/// controller.setValue(0.75);
/// controller.setRange(0.2, 0.8);
/// ```
class SliderController extends ValueNotifier<SliderValue>
    with ComponentController<SliderValue> {
  /// Creates a [SliderController] with the specified initial value.
  ///
  /// The [value] parameter provides the initial slider configuration as a
  /// [SliderValue]. The controller notifies listeners when the value changes
  /// through any method calls or direct value assignment.
  ///
  /// Example:
  /// ```dart
  /// final controller = SliderController(SliderValue.single(0.3));
  /// ```
  SliderController(super.value);

  /// Sets the slider to a single value configuration.
  ///
  /// Converts the slider to single-thumb mode with the specified [value].
  /// The value should be within the slider's min/max bounds.
  void setValue(double value) {
    this.value = SliderValue.single(value);
  }

  /// Sets the slider to a range value configuration.
  ///
  /// Converts the slider to dual-thumb mode with the specified [start] and [end] values.
  /// The values should be within the slider's min/max bounds with start <= end.
  void setRange(double start, double end) {
    value = SliderValue.ranged(start, end);
  }

  /// Returns true if the slider is in single-value mode.
  bool get isSingle => !value.isRanged;

  /// Returns true if the slider is in range mode.
  bool get isRanged => value.isRanged;

  /// Gets the current single value (valid only in single mode).
  ///
  /// Throws an exception if called when the slider is in range mode.
  double get singleValue => value.value;

  /// Gets the current range start value (valid only in range mode).
  ///
  /// Throws an exception if called when the slider is in single mode.
  double get rangeStart => value.start;

  /// Gets the current range end value (valid only in range mode).
  ///
  /// Throws an exception if called when the slider is in single mode.
  double get rangeEnd => value.end;
}

/// Reactive slider with automatic state management and controller support.
///
/// A high-level slider widget that provides automatic state management through
/// the controlled component pattern. Supports both single-value and range sliders
/// with comprehensive customization options for styling, behavior, and interaction.
///
/// ## Features
///
/// - **Single and range modes**: Unified interface for different slider types
/// - **Discrete divisions**: Optional snap-to-value behavior with tick marks
/// - **Keyboard navigation**: Full arrow key support with custom step sizes
/// - **Hint values**: Visual preview of suggested or default values
/// - **Accessibility support**: Screen reader compatibility and semantic labels
/// - **Form integration**: Automatic validation and form field registration
///
/// ## Usage Patterns
///
/// **Controller-based (recommended for complex state):**
/// ```dart
/// final controller = SliderController(SliderValue.single(0.5));
///
/// ControlledSlider(
///   controller: controller,
///   min: 0.0,
///   max: 100.0,
///   divisions: 100,
/// )
/// ```
///
/// **Callback-based (simple state management):**
/// ```dart
/// double currentValue = 50.0;
///
/// ControlledSlider(
///   initialValue: SliderValue.single(currentValue),
///   onChanged: (value) => setState(() => currentValue = value.single),
///   min: 0.0,
///   max: 100.0,
/// )
/// ```
class ControlledSlider extends StatelessWidget
    with ControlledComponent<SliderValue> {
  @override
  final SliderValue initialValue;
  @override
  final ValueChanged<SliderValue>? onChanged;
  @override
  final SliderController? controller;
  @override
  final bool enabled;

  /// Callback invoked when the user starts changing the slider value.
  ///
  /// Called once when the user begins dragging the slider thumb or interacting
  /// with the slider track. Receives the initial [SliderValue] at the start of
  /// the interaction.
  final ValueChanged<SliderValue>? onChangeStart;

  /// Callback invoked when the user finishes changing the slider value.
  ///
  /// Called once when the user releases the slider thumb or completes the
  /// interaction. Receives the final [SliderValue] at the end of the interaction.
  final ValueChanged<SliderValue>? onChangeEnd;

  /// Receives the rollback value on cancellation. External updates during
  /// the gesture take precedence over the value at drag start.
  /// No end callback is emitted. Keep durable writes in [onChangeEnd].
  final ValueChanged<SliderValue>? onChangeCancel;

  /// The minimum value the slider can represent.
  ///
  /// Defaults to `0`. Must be less than [max].
  final double min;

  /// The maximum value the slider can represent.
  ///
  /// Defaults to `1`. Must be greater than [min].
  final double max;

  /// The number of discrete divisions the slider range is divided into.
  ///
  /// If `null`, the slider is continuous. If non-null, the slider will snap to
  /// discrete values in the range `[min, max]`.
  final int? divisions;

  /// An optional hint value displayed on the slider track.
  ///
  /// Provides visual feedback showing a target or reference value. The hint is
  /// typically rendered as a subtle marker on the track.
  final SliderValue? hintValue;

  /// The step size for keyboard increment actions.
  ///
  /// When the user presses the increase key, the slider value will increase by
  /// this amount. If `null`, a default increment is used.
  final double? increaseStep;

  /// The step size for keyboard decrement actions.
  ///
  /// When the user presses the decrease key, the slider value will decrease by
  /// this amount. If `null`, a default decrement is used.
  final double? decreaseStep;

  /// Restore the controller and preview on cancellation. Set to false for
  /// live controls such as playback position that must keep the latest value.
  final bool restoreOnCancel;

  /// Creates a [ControlledSlider].
  ///
  /// A controlled slider that manages its state either through an external
  /// [controller] or internal state with [initialValue]. Use this when you need
  /// programmatic control over the slider value.
  ///
  /// Parameters:
  /// - [controller] (`SliderController?`, optional): External controller for
  ///   managing slider state. If provided, it becomes the source of truth.
  /// - [initialValue] (`SliderValue`, default: `SliderValue.single(0)`): Initial
  ///   value when no controller is provided.
  /// - [onChanged] (`ValueChanged<SliderValue>?`, optional): Called when the
  ///   slider value changes during interaction.
  /// - [onChangeStart] (`ValueChanged<SliderValue>?`, optional): Called when the
  ///   user begins interaction.
  /// - [onChangeEnd] (`ValueChanged<SliderValue>?`, optional): Called when the
  ///   user completes interaction.
  /// - [min] (`double`, default: `0`): Minimum slider value.
  /// - [max] (`double`, default: `1`): Maximum slider value.
  /// - [divisions] (`int?`, optional): Number of discrete divisions. If `null`,
  ///   the slider is continuous.
  /// - [hintValue] (`SliderValue?`, optional): Visual hint marker on the track.
  /// - [increaseStep] (`double?`, optional): Keyboard increment step size.
  /// - [decreaseStep] (`double?`, optional): Keyboard decrement step size.
  /// - [enabled] (`bool`, default: `true`): Whether the slider is interactive.
  ///
  /// Example:
  /// ```dart
  /// final controller = SliderController(SliderValue.single(0.5));
  ///
  /// ControlledSlider(
  ///   controller: controller,
  ///   min: 0.0,
  ///   max: 100.0,
  ///   divisions: 100,
  ///   onChanged: (value) => print('Value: $value'),
  /// )
  /// ```
  const ControlledSlider({
    super.key,
    this.controller,
    this.initialValue = const SliderValue.single(0),
    this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.onChangeCancel,
    this.restoreOnCancel = true,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.hintValue,
    this.increaseStep,
    this.decreaseStep,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return ControlledComponentAdapter<SliderValue>(
      // Never redirect the previous gesture's callback into a new controller.
      key: ObjectKey(controller),
      controller: controller,
      initialValue: initialValue,
      builder: (context, data) {
        var preview = data.value;
        void write(SliderValue next) {
          preview = next;
          data.onChanged(next);
          onChanged?.call(next);
        }

        return Slider._controlled(this, data.value, write, (rollback) {
          if (restoreOnCancel && (controller?.value ?? preview) != rollback) {
            write(rollback);
          }
          onChangeCancel?.call(rollback);
        });
      },
    );
  }
}

/// Represents a slider value, supporting both single and range configurations.
///
/// A [SliderValue] can represent either a single point value or a dual-thumb
/// range with start and end values. Use [SliderValue.single] for single-thumb
/// sliders and [SliderValue.ranged] for range sliders.
///
/// This class provides value interpolation, division rounding, and comparison
/// operations needed for slider animations and discrete value snapping.
///
/// Example:
/// ```dart
/// // Single value slider
/// final single = SliderValue.single(0.5);
/// print(single.value); // 0.5
///
/// // Range slider
/// final range = SliderValue.ranged(0.2, 0.8);
/// print(range.start); // 0.2
/// print(range.end);   // 0.8
/// ```
class SliderValue {
  /// Linearly interpolates between two [SliderValue] objects.
  ///
  /// Returns `null` if either [a] or [b] is `null`, or if the values have
  /// mismatched types (one single, one ranged). Otherwise, interpolates between
  /// the values using the interpolation factor [t] (typically 0.0 to 1.0).
  ///
  /// Parameters:
  /// - [a] (`SliderValue?`, optional): Start value for interpolation.
  /// - [b] (`SliderValue?`, optional): End value for interpolation.
  /// - [t] (`double`, required): Interpolation factor, where 0.0 returns [a]
  ///   and 1.0 returns [b].
  ///
  /// Returns: `SliderValue?` — interpolated value, or `null` if incompatible.
  static SliderValue? lerp(SliderValue? a, SliderValue? b, double t) {
    if (a == null || b == null) return null;
    if (a.isRanged && b.isRanged) {
      return SliderValue.ranged(
        lerpDouble(a.start, b.start, t)!,
        lerpDouble(a.end, b.end, t)!,
      );
    } else if (!a.isRanged && !b.isRanged) {
      return SliderValue.single(lerpDouble(a.value, b.value, t)!);
    }
    return null;
  }

  final double?
  _start; // if start is null, it means its not ranged slider, its a single value slider
  // if its a single value slider, then the trackbar is clickable and the thumb can be dragged
  // if its a ranged slider, then the trackbar is not clickable and the thumb can be dragged
  final double _end;

  /// Creates a single-value [SliderValue] with the specified [value].
  ///
  /// Use this constructor for standard single-thumb sliders. The slider will
  /// have one draggable thumb and a clickable track.
  ///
  /// Parameters:
  /// - [value] (`double`, required): The slider value position.
  ///
  /// Example:
  /// ```dart
  /// final slider = SliderValue.single(0.75);
  /// ```
  const SliderValue.single(double value) : _start = null, _end = value;

  /// Creates a range [SliderValue] with start and end positions.
  ///
  /// Use this constructor for dual-thumb range sliders. The slider will have
  /// two draggable thumbs but a non-clickable track.
  ///
  /// Parameters:
  /// - [_start] (`double`, required): The start position of the range.
  /// - [_end] (`double`, required): The end position of the range.
  ///
  /// Example:
  /// ```dart
  /// final range = SliderValue.ranged(0.2, 0.8);
  /// ```
  const SliderValue.ranged(double this._start, this._end);

  /// Whether this is a range slider value (dual-thumb).
  ///
  /// Returns `true` if created with [SliderValue.ranged], `false` if created
  /// with [SliderValue.single].
  bool get isRanged => _start != null;

  /// The start position of the slider value.
  ///
  /// For ranged sliders, returns the actual start position. For single-value
  /// sliders, returns the same as [value].
  double get start => _start ?? _end;

  /// The end position of the slider value.
  ///
  /// For ranged sliders, returns the end position. For single-value sliders,
  /// returns the same as [value].
  double get end => _end;

  /// The value position for single-value sliders.
  ///
  /// Always returns the end position. For single-value sliders, this is the
  /// primary value. For ranged sliders, this returns the end of the range.
  double get value => _end;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SliderValue && other._start == _start && other._end == _end;
  }

  @override
  int get hashCode => _start.hashCode ^ _end.hashCode;

  /// Rounds the slider value to discrete divisions.
  ///
  /// Snaps the value(s) to the nearest division point based on the specified
  /// number of [divisions]. Useful for creating discrete stepped sliders.
  ///
  /// Parameters:
  /// - [divisions] (`int`, required): Number of discrete steps.
  ///
  /// Returns: `SliderValue` — rounded value.
  ///
  /// Example:
  /// ```dart
  /// final value = SliderValue.single(0.333);
  /// final rounded = value.roundToDivisions(10);
  /// // Results in SliderValue.single(0.3)
  /// ```
  SliderValue roundToDivisions(int divisions) {
    if (!isRanged) {
      return SliderValue.single((_end * divisions).round() / divisions);
    }
    return SliderValue.ranged(
      (_start! * divisions).round() / divisions,
      (_end * divisions).round() / divisions,
    );
  }
}

/// Theme for [Slider].
class SliderTheme extends ComponentThemeData {
  /// Height of the track.
  final double? trackHeight;

  /// Color of the inactive track.
  final Color? trackColor;

  /// Color of the active portion of the track.
  final Color? valueColor;

  /// Color of the inactive track when disabled.
  final Color? disabledTrackColor;

  /// Color of the active track when disabled.
  final Color? disabledValueColor;

  /// Background color of the thumb.
  final Color? thumbColor;

  /// Border color of the thumb.
  final Color? thumbBorderColor;

  /// Border color of the thumb when focused.
  final Color? thumbFocusedBorderColor;

  /// Size of the thumb.
  final double? thumbSize;

  /// Creates a [SliderTheme].
  const SliderTheme({
    this.trackHeight,
    this.trackColor,
    this.valueColor,
    this.disabledTrackColor,
    this.disabledValueColor,
    this.thumbColor,
    this.thumbBorderColor,
    this.thumbFocusedBorderColor,
    this.thumbSize,
  });

  /// Returns a copy of this theme with the given fields replaced.
  SliderTheme copyWith({
    ValueGetter<double?>? trackHeight,
    ValueGetter<Color?>? trackColor,
    ValueGetter<Color?>? valueColor,
    ValueGetter<Color?>? disabledTrackColor,
    ValueGetter<Color?>? disabledValueColor,
    ValueGetter<Color?>? thumbColor,
    ValueGetter<Color?>? thumbBorderColor,
    ValueGetter<Color?>? thumbFocusedBorderColor,
    ValueGetter<double?>? thumbSize,
  }) {
    return SliderTheme(
      trackHeight: trackHeight == null ? this.trackHeight : trackHeight(),
      trackColor: trackColor == null ? this.trackColor : trackColor(),
      valueColor: valueColor == null ? this.valueColor : valueColor(),
      disabledTrackColor: disabledTrackColor == null
          ? this.disabledTrackColor
          : disabledTrackColor(),
      disabledValueColor: disabledValueColor == null
          ? this.disabledValueColor
          : disabledValueColor(),
      thumbColor: thumbColor == null ? this.thumbColor : thumbColor(),
      thumbBorderColor: thumbBorderColor == null
          ? this.thumbBorderColor
          : thumbBorderColor(),
      thumbFocusedBorderColor: thumbFocusedBorderColor == null
          ? this.thumbFocusedBorderColor
          : thumbFocusedBorderColor(),
      thumbSize: thumbSize == null ? this.thumbSize : thumbSize(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SliderTheme &&
        other.trackHeight == trackHeight &&
        other.trackColor == trackColor &&
        other.valueColor == valueColor &&
        other.disabledTrackColor == disabledTrackColor &&
        other.disabledValueColor == disabledValueColor &&
        other.thumbColor == thumbColor &&
        other.thumbBorderColor == thumbBorderColor &&
        other.thumbFocusedBorderColor == thumbFocusedBorderColor &&
        other.thumbSize == thumbSize;
  }

  @override
  int get hashCode => Object.hash(
    trackHeight,
    trackColor,
    valueColor,
    disabledTrackColor,
    disabledValueColor,
    thumbColor,
    thumbBorderColor,
    thumbFocusedBorderColor,
    thumbSize,
  );
}

/// Intent for increasing the slider value via keyboard shortcuts.
///
/// Used with Flutter's shortcuts and actions system to handle keyboard
/// input for incrementing slider values. Typically bound to arrow keys.
class IncreaseSliderValue extends Intent {
  /// Creates an [IncreaseSliderValue] intent.
  const IncreaseSliderValue();
}

/// Intent for decreasing the slider value via keyboard shortcuts.
///
/// Used with Flutter's shortcuts and actions system to handle keyboard
/// input for decrementing slider values. Typically bound to arrow keys.
class DecreaseSliderValue extends Intent {
  /// Creates a [DecreaseSliderValue] intent.
  const DecreaseSliderValue();
}

/// A Material Design slider widget for selecting values or ranges.
///
/// A highly customizable slider supporting both single-value and range
/// selection modes. Provides keyboard navigation, discrete divisions,
/// hint values, and comprehensive theming options.
///
/// Unlike [ControlledSlider], this widget is uncontrolled and requires
/// explicit value management through [onChanged]. For a controlled
/// alternative with automatic state management, use [ControlledSlider].
///
/// Example:
/// ```dart
/// Slider(
///   value: SliderValue.single(0.5),
///   min: 0.0,
///   max: 1.0,
///   divisions: 10,
///   onChanged: (newValue) {
///     setState(() => value = newValue);
///   },
/// )
/// ```
class Slider extends StatefulWidget implements Styleable<SliderTheme> {
  /// Overrides the inherited style for this widget only.
  @override
  final SliderTheme? theme;

  /// The current value of the slider.
  ///
  /// Can be either a single value or a range. The slider's visual state
  /// reflects this value.
  final SliderValue value;

  /// Callback invoked when the slider value changes.
  ///
  /// Called repeatedly during slider interaction as the user drags the thumb
  /// or clicks the track. Receives the new [SliderValue].
  final ValueChanged<SliderValue>? onChanged;

  /// Callback invoked when the user starts changing the slider value.
  ///
  /// Called once when interaction begins. Receives the initial [SliderValue].
  final ValueChanged<SliderValue>? onChangeStart;

  /// Callback invoked when the user finishes changing the slider value.
  ///
  /// Called once when interaction ends. Receives the final [SliderValue].
  final ValueChanged<SliderValue>? onChangeEnd;

  /// Receives the rollback value on cancellation. External updates during
  /// the gesture take precedence over the value at drag start.
  /// No end callback is emitted. Keep durable writes in [onChangeEnd].
  final ValueChanged<SliderValue>? onChangeCancel;

  /// The minimum value the slider can represent.
  ///
  /// Defaults to `0`. Must be less than [max].
  final double min;

  /// The maximum value the slider can represent.
  ///
  /// Defaults to `1`. Must be greater than [min].
  final double max;

  /// The number of discrete divisions the slider range is divided into.
  ///
  /// If `null`, the slider is continuous. If specified, the slider snaps to
  /// discrete values.
  final int? divisions;

  /// An optional hint value displayed on the slider track.
  ///
  /// Renders as a visual marker showing a target or reference position.
  final SliderValue? hintValue;

  /// The step size for keyboard increment actions.
  ///
  /// Used when the user triggers increase actions via keyboard. If `null`,
  /// a default step is calculated based on the slider range.
  final double? increaseStep;

  /// The step size for keyboard decrement actions.
  ///
  /// Used when the user triggers decrease actions via keyboard. If `null`,
  /// a default step is calculated based on the slider range.
  final double? decreaseStep;

  /// Whether the slider is interactive.
  ///
  /// When `false` or `null` with no [onChanged] callback, the slider is
  /// displayed in a disabled state and does not respond to user input.
  final bool? enabled;

  /// Creates a [Slider].
  ///
  /// Parameters:
  /// - [value] (`SliderValue`, required): Current slider value.
  /// - [onChanged] (`ValueChanged<SliderValue>?`, optional): Value change callback.
  /// - [onChangeStart] (`ValueChanged<SliderValue>?`, optional): Interaction start callback.
  /// - [onChangeEnd] (`ValueChanged<SliderValue>?`, optional): Interaction end callback.
  /// - [min] (`double`, default: `0`): Minimum value.
  /// - [max] (`double`, default: `1`): Maximum value.
  /// - [divisions] (`int?`, optional): Number of discrete divisions.
  /// - [hintValue] (`SliderValue?`, optional): Visual hint marker.
  /// - [increaseStep] (`double?`, optional): Keyboard increment step.
  /// - [decreaseStep] (`double?`, optional): Keyboard decrement step.
  /// - [enabled] (`bool?`, optional): Whether interactive.
  ///
  /// Example:
  /// ```dart
  /// Slider(
  ///   value: SliderValue.ranged(0.2, 0.8),
  ///   min: 0.0,
  ///   max: 1.0,
  ///   onChanged: (value) => print('Range: ${value.start}-${value.end}'),
  /// )
  /// ```
  const Slider({
    this.theme,
    super.key,
    required this.value,
    this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.onChangeCancel,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.hintValue,
    this.increaseStep,
    this.decreaseStep,
    this.enabled = true,
  }) : _managed = false,
       _controller = null,
       assert(min <= max);

  final bool _managed;
  final SliderController? _controller;

  Slider._controlled(
    ControlledSlider config,
    this.value,
    this.onChanged,
    this.onChangeCancel,
  ) : assert(config.min <= config.max),
      _managed = true,
      _controller = config.controller,
      theme = null,
      min = config.min,
      max = config.max,
      divisions = config.divisions,
      hintValue = config.hintValue,
      increaseStep = config.increaseStep,
      decreaseStep = config.decreaseStep,
      enabled = config.enabled,
      onChangeStart = config.onChangeStart,
      onChangeEnd = config.onChangeEnd;

  @override
  State<Slider> createState() => _SliderState();
}

// Filter before arena registration: the default drag recognizer can switch
// to a later pointer even if the first pointer still owns the thumb.
class _SliderDrag extends gestures.HorizontalDragGestureRecognizer {
  final bool Function() available;
  _SliderDrag(this.available);

  @override
  bool isPointerAllowed(gestures.PointerEvent event) =>
      available() && super.isPointerAllowed(event);
}

class _SliderTap extends gestures.TapGestureRecognizer {
  final bool Function() available;
  _SliderTap(this.available);

  @override
  bool isPointerAllowed(gestures.PointerDownEvent event) =>
      available() && super.isPointerAllowed(event);
}

class _SliderState extends State<Slider>
    with FormValueSupplier<SliderValue, Slider>
    implements ReplacementNormalizer {
  @override
  Object? normalizeReplacement(Object? value) =>
      value is SliderValue ? _external(_normalize(value)) : value;

  late SliderValue
  _currentValue; // used for the thumb position (not the trackbar)
  SliderValue? _dragOrigin;
  SliderValue? _preview;
  int? _pointer;
  int _gesture = 0;
  SliderValue? _terminalValue;
  bool _syncScheduled = false;
  SliderController? _correctionModel;

  void _clearCorrection() {
    _correctionModel?.removeListener(_modelWrite);
    _correctionModel = null;
  }

  void _watchModel() {
    final model = !_dragging && Data.maybeFind<FormFieldHandle>(context) != null
        ? widget._controller
        : null;
    if (identical(_correctionModel, model)) return;
    _clearCorrection();
    _correctionModel = model;
    model?.addListener(_modelWrite);
  }

  // A deliberate edit can equal the supplier's pre-correction cache while
  // the entry has already published a different value. Only explicit writes
  // may invalidate the pending correction, never a passive widget rebuild.
  void _publishEdit(SliderValue value) {
    if (value == formValue && _corrected != null) {
      Data.maybeFind<FormFieldHandle>(context)?.reportNewFormValue(value);
    } else {
      formValue = value;
    }
  }

  // Report every intervening write, even A -> B -> A. The form entry then
  // drops its pending post-frame replacement before it can change the model.
  void _modelWrite() {
    final model = _correctionModel;
    if (model == null || !mounted) return;
    _terminalValue = null;
    _publishEdit(_external(_normalize(model.value)));
  }

  // Submission may have finished in a microtask or inside a callback, while
  // the supplier is still waiting for the frame. Read at the point of use.
  SliderValue? get _corrected {
    if (!widget._managed) return null;
    final key = Data.maybeFind<FormFieldHandle>(context)?.formKey;
    if (key == null) return null;
    final published = Data.maybeFind<FormController>(context)?.getValue(key);
    return published is SliderValue && published != formValue ? published : null;
  }

  SliderValue? get _liveValue => _corrected ?? widget._controller?.value;

  bool _superseded = false;
  SliderController? _recognizing;

  void _markSuperseded() => _superseded = true;

  void _stopRecognizing() {
    _recognizing?.removeListener(_markSuperseded);
    _recognizing = null;
  }

  void _controllerChanged() {
    if (!_dragging) return;
    final current = widget._controller!.value;
    if (current == _preview) return;
    // The model changed outside this gesture. Stop accepting deltas now,
    // even if move/up arrive before the next widget rebuild.
    _dragOrigin = current;
    _cancelDrag(defer: true, external: true);
    // The listener installed by _watchModel will only see subsequent writes.
    // A submit in this frame must already observe the interrupting write.
    _modelWrite();
  }

  void _releaseDrag() {
    if (_dragging) widget._controller?.removeListener(_controllerChanged);
    _dragging = false;
    _dragOrigin = null;
    _preview = null;
  }

  @override
  void dispose() {
    _gesture++;
    _pointer = null;
    _stopRecognizing();
    _clearCorrection();
    _releaseDrag();
    super.dispose();
  }

  // trackbar position uses the widget.value
  bool _dragging = false;
  bool _moveStart = false;

  bool _focusing = false;
  bool _focusingEnd = false;
  late NumberFormat _numberFormat;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _watchModel();
    _numberFormat = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    )..maximumFractionDigits = 12;
  }

  bool get enabled =>
      widget.enabled != false &&
      (widget.onChanged != null ||
          (widget.enabled == true &&
              (widget.onChangeStart != null || widget.onChangeEnd != null)));

  @override
  void initState() {
    super.initState();
    _currentValue = _normalized;
    formValue = _external(_currentValue);
  }

  // Only thumb positions are normalized. Snap before converting to domain
  // values, so callbacks and the semantics preview use the same grid.
  double _unit(double value) => widget.max == widget.min
      ? 0
      : ((value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);

  double _snap(double position) {
    final divisions = widget.divisions;
    final bounded = position.clamp(0.0, 1.0);
    return divisions == null
        ? bounded
        : (bounded * divisions).round() / divisions;
  }

  double _actual(double position) {
    final snapped = _snap(position);
    if (snapped == 1) return widget.max;
    return widget.min + snapped * (widget.max - widget.min);
  }

  SliderValue get _normalized => _normalize(widget.value);

  SliderValue _normalize(SliderValue value) {
    if (!value.isRanged) return SliderValue.single(_unit(value.value));
    return SliderValue.ranged(
      _unit(min(value.start, value.end)),
      _unit(max(value.start, value.end)),
    );
  }

  SliderValue _external(SliderValue value) => value.isRanged
      ? SliderValue.ranged(_actual(value.start), _actual(value.end))
      : SliderValue.single(_actual(value.value));

  SliderValue _move(double position, bool start) {
    final bounded = position.clamp(0.0, 1.0);
    final current = _currentValue;
    if (!current.isRanged) return SliderValue.single(bounded);
    return start
        ? SliderValue.ranged(min(bounded, current.end), current.end)
        : SliderValue.ranged(current.start, max(bounded, current.start));
  }

  bool _nearestStart(double position) {
    if (!_currentValue.isRanged) return false;
    final start = _snap(_currentValue.start);
    final end = _snap(_currentValue.end);
    if (start == end) return position < start;
    return (position - start).abs() < (position - end).abs();
  }

  void _select(SliderValue next, {SliderValue Function()? stepFromCurrent}) {
    if (!enabled || _dragging) return;
    final controller = widget._controller;
    final pending = _corrected;
    final before = pending ?? controller?.value ?? _external(_currentValue);
    var value = _external(next);
    final epoch = ++_gesture;
    var superseded = false;
    final onStart = widget.onChangeStart;
    if (onStart != null) {
      void markWrite() => superseded = true;
      controller?.addListener(markWrite);
      try {
        onStart(value);
      } finally {
        controller?.removeListener(markWrite);
      }
      if (!mounted || _gesture != epoch) return;
    }
    // onChangeStart may have synchronously submitted a correction. Apply
    // relative input to that value. A stale absolute proposal must yield.
    final corrected = onStart == null ? pending : _corrected;
    if (!superseded && corrected != null && corrected != before) {
      _currentValue = _normalize(corrected);
      value = stepFromCurrent == null ? corrected : _external(stepFromCurrent());
    }
    // A tap or clamped step can acknowledge a pending correction. Commit it
    // now so the post-frame replacement cannot send a second end event.
    if (!superseded && (value != before || corrected != null)) {
      // The adapter writes the controller synchronously before notifying the
      // caller. Its listener publishes that edit once, including a subsequent
      // write from the callback. Internal or unchanged models have no such event.
      if (widget._managed &&
          (_correctionModel == null || controller?.value == value)) {
        _publishEdit(value);
      }
      widget.onChanged?.call(value);
    }
    if (!mounted || _gesture != epoch) return;
    _finish(value);
    if (!mounted || _gesture != epoch) return;
    setState(() => _currentValue = _normalize(_liveValue ?? value));
    _scheduleExternalSync();
  }

  @override
  void didUpdateWidget(covariant Slider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _terminalValue) {
      _terminalValue = null;
    }
    _watchModel();
    final domainChanged =
        widget.min != oldWidget.min ||
        widget.max != oldWidget.max ||
        widget.value.isRanged != oldWidget.value.isRanged ||
        widget.divisions != oldWidget.divisions;
    if (_dragging &&
        widget.value != oldWidget.value &&
        widget.value != _preview) {
      // The caller replaced the model. Subsequent movement starts there.
      _dragOrigin = widget.value;
      _currentValue = _normalized;
      _preview = null;
    }
    if (_dragging && (domainChanged || !enabled)) {
      if (domainChanged) {
        final origin = _dragOrigin!;
        double bounded(double v) => v.clamp(widget.min, widget.max).toDouble();
        _dragOrigin = origin.isRanged
            ? SliderValue.ranged(bounded(origin.start), bounded(origin.end))
            : SliderValue.single(bounded(origin.value));
      }
      _cancelDrag(defer: true);
    }
    if (!_dragging) _currentValue = _normalized;
    formValue = _external(_normalized);
  }

  void _cancelDrag({bool defer = false, bool external = false}) {
    if (!_dragging) return;
    final origin = _dragOrigin!;
    final preview = _preview ?? _external(_currentValue);
    _releaseDrag();
    _watchModel();
    void cancel(SliderValue rollback, SliderValue live) {
      if (widget._managed) {
        // The adapter writes its internal model before notifying the caller,
        // but the supplier would otherwise only see it on the next rebuild.
        final owner = context.findAncestorWidgetOfExactType<ControlledSlider>();
        final effective = owner?.restoreOnCancel == false ? live : rollback;
        _currentValue = _normalize(effective);
        _publishEdit(_external(_currentValue));
      }
      widget.onChangeCancel?.call(rollback);
    }
    if (defer) {
      final epoch = _gesture;
      final snapshot = widget;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || epoch != _gesture) return;
        final current = widget._controller?.value ?? widget.value;
        final changed = external || current != snapshot.value;
        _terminalValue = current;
        cancel(changed ? current : origin, current);
      });
    } else {
      final live = widget._controller?.value ?? preview;
      _terminalValue = live;
      cancel(origin, live);
    }
    _scheduleExternalSync();
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _scheduleExternalSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted || _dragging) return;
      final actual = _normalized;
      if (_currentValue != actual) setState(() => _currentValue = actual);
      formValue = _external(actual);
    });
  }

  void _finish(SliderValue value) {
    final committed = widget._controller?.value ?? value;
    _terminalValue = committed;
    // A plain Slider only proposes changes. Its parent confirms them by
    // rebuilding with a new value, and may reject or transform them.
    if (!widget._managed) {
      widget.onChangeEnd?.call(committed);
      return;
    }
    // An end handler may synchronously call submitForm before the next build.
    final effective = _external(_normalize(committed));
    if (formValue != effective) _publishEdit(effective);
    if (widget._controller != _correctionModel) _watchModel();
    widget.onChangeEnd?.call(_corrected ?? effective);
  }

  @override
  void didReplaceFormValue(SliderValue value) {
    // Normalization commits the corrected value and consumes this drag.
    // Detach before writing so the controller cannot also emit a cancel.
    _clearCorrection();
    final alreadyFinished = !_dragging && _terminalValue == widget.value;
    _gesture++;
    _releaseDrag();
    widget.onChanged?.call(value);
    if (!alreadyFinished) _finish(value);
    _watchModel();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scaling = theme.scaling;
    final densityGap = theme.density.baseGap * scaling;
    final height = max(theme.minimumTouchTarget, 16 * scaling);
    return Container(
      constraints: BoxConstraints(
        minWidth: 20 * scaling,
        minHeight: height,
        maxHeight: height,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: densityGap * 0.5),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // A platform cancel can reach the drag recognizer as a normal
            // drag end after it has won the gesture arena. Do not commit it.
            bool available() => _pointer == null;
            return Listener(
              onPointerDown: (event) {
                if (_pointer != null) return;
                _pointer = event.pointer;
                // Track every write, including changes back to the initial value.
                _superseded = false;
                _recognizing = widget._controller;
                _recognizing?.addListener(_markSuperseded);
              },
              onPointerUp: (event) {
                if (_pointer != event.pointer) return;
                _pointer = null;
                _stopRecognizing();
              },
              onPointerCancel: (event) {
                if (_pointer != event.pointer) return;
                _pointer = null;
                _stopRecognizing();
                _cancelDrag();
              },
              child: widgets.RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: {
                  if (enabled)
                    _SliderTap:
                        widgets.GestureRecognizerFactoryWithHandlers<
                          _SliderTap
                        >(() => _SliderTap(available), (tap) {
                          tap.onTapUp = (details) {
                            if (_superseded) return;
                            final model = _liveValue;
                            if (model != null) {
                              _currentValue = _normalize(model);
                            }
                            final position =
                                details.localPosition.dx / constraints.maxWidth;
                            _select(_move(position, _nearestStart(position)));
                          };
                        }),
                  if (enabled)
                    _SliderDrag:
                        widgets.GestureRecognizerFactoryWithHandlers<
                          _SliderDrag
                        >(() => _SliderDrag(available), (drag) {
                          drag.onStart = (details) {
                            _stopRecognizing();
                            _gesture++;
                            _dragging = true;
                            widget._controller?.addListener(_controllerChanged);
                            final live = _liveValue;
                            _dragOrigin = live ?? widget.value;
                            _clearCorrection();
                            _preview = null;
                            if (_superseded) {
                              _cancelDrag(defer: true, external: true);
                              return;
                            }
                            if (live != null) _currentValue = _normalize(live);
                            _moveStart = _nearestStart(
                              details.localPosition.dx / constraints.maxWidth,
                            );
                            widget.onChangeStart?.call(
                              _external(_currentValue),
                            );
                            // Adopt a submitted correction before the first delta.
                            // The next build then acknowledges it without ending
                            // this gesture, even when no tick has been crossed.
                            if (!_dragging) return;
                            final correction = _corrected;
                            if (correction != null) {
                              _dragOrigin = correction;
                              _currentValue = _normalize(correction);
                              _moveStart = _nearestStart(
                                details.localPosition.dx / constraints.maxWidth,
                              );
                              _preview = correction;
                              widget.onChanged?.call(correction);
                            }
                          };
                          drag.onUpdate = (details) {
                            if (!_dragging) return;
                            final position = _moveStart
                                ? _currentValue.start
                                : _currentValue.end;
                            final delta =
                                details.primaryDelta! / constraints.maxWidth;
                            if (_currentValue.isRanged &&
                                _currentValue.start == _currentValue.end &&
                                _dragOrigin?.start == _dragOrigin?.end) {
                              _moveStart = delta < 0;
                            }
                            final next = _move(position + delta, _moveStart);
                            final value = _external(next);
                            if (value != _external(_currentValue)) {
                              _preview = value;
                              if (widget._managed) _publishEdit(value);
                              widget.onChanged?.call(value);
                            }
                            setState(() => _currentValue = next);
                          };
                          drag.onCancel = _cancelDrag;
                          drag.onEnd = (details) {
                            if (!_dragging) return;
                            _releaseDrag();
                            final value = _external(_currentValue);
                            _finish(value);
                            _scheduleExternalSync();
                          };
                        }),
                },
                child: MouseRegion(
                  cursor: !enabled
                      ? SystemMouseCursors.forbidden
                      : SystemMouseCursors.basic,
                  child: Center(
                    child: SizedBox(
                      height: 16 * scaling,
                      child: widget.value.isRanged
                          ? buildRangedSlider(context, constraints, theme)
                          : buildSingleSlider(context, constraints, theme),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget buildSingleSlider(
    BuildContext context,
    BoxConstraints constraints,
    ThemeData theme,
  ) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        buildTrackBar(context, constraints, theme),
        if (widget.hintValue != null) buildHint(context, constraints, theme),
        buildTrackValue(context, constraints, theme),
        buildThumb(
          context,
          constraints,
          theme,
          _currentValue.value,
          _focusing,
          (focusing) {
            setState(() {
              _focusing = focusing;
            });
          },
          false,
        ),
      ],
    );
  }

  Widget buildHint(
    BuildContext context,
    BoxConstraints constraints,
    ThemeData theme,
  ) {
    final theme = Theme.of(context);
    final scaling = theme.scaling;

    return AnimatedValueBuilder(
      value: widget.hintValue,
      duration: _dragging ? Duration.zero : kDefaultDuration,
      curve: Curves.easeInOut,
      lerp: SliderValue.lerp,
      builder: (context, hintValue, _) {
        var start = hintValue!.start;
        var end = hintValue.end;
        var newStart = min(start, end);
        var newEnd = max(start, end);
        var left = _unit(newStart) * constraints.maxWidth;
        var right = (1 - _unit(newEnd)) * constraints.maxWidth;
        return Positioned(
          left: !_isRanged ? 0 : left,
          right: right,
          top: 0,
          bottom: 0,
          child: Center(
            child: Container(
              height: 6 * scaling,
              decoration: BoxDecoration(
                color: theme.colorScheme.primarySubtle,
                borderRadius: BorderRadius.circular(theme.radiusSm),
              ),
            ),
          ),
        );
      },
    );
  }

  bool get _isRanged => widget.value.isRanged;

  Widget buildTrackValue(
    BuildContext context,
    BoxConstraints constraints,
    ThemeData theme,
  ) {
    final theme = Theme.of(context);
    final scaling = theme.scaling;
    final compTheme =
        widget.theme ?? ComponentTheme.maybeOf<SliderTheme>(context);
    final value = _external(_normalized);
    final newStart = value.start;
    final newEnd = value.end;

    return AnimatedValueBuilder(
      value: Offset(newStart, newEnd),
      duration: _dragging && widget.divisions == null
          ? Duration.zero
          : kDefaultDuration,
      curve: Curves.easeInOut,
      lerp: Offset.lerp,
      builder: (context, value, _) {
        var newStart = value!.dx;
        var newEnd = value.dy;
        var left = _unit(newStart) * constraints.maxWidth;
        var right = (1 - _unit(newEnd)) * constraints.maxWidth;
        return Positioned(
          left: !_isRanged ? 0 : left,
          right: right,
          top: 0,
          bottom: 0,
          child: Center(
            child: Container(
              height: (compTheme?.trackHeight ?? 6) * scaling,
              decoration: BoxDecoration(
                color: enabled
                    ? (compTheme?.valueColor ??
                          theme.colorScheme.primarySubtleForeground)
                    : (compTheme?.disabledValueColor ??
                          theme.colorScheme.mutedForeground),
                borderRadius: BorderRadius.circular(theme.radiusSm),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget buildTrackBar(
    BuildContext context,
    BoxConstraints constraints,
    ThemeData theme,
  ) {
    final theme = Theme.of(context);
    final scaling = theme.scaling;
    final compTheme =
        widget.theme ?? ComponentTheme.maybeOf<SliderTheme>(context);
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      bottom: 0,
      child: Center(
        child: Container(
          height: (compTheme?.trackHeight ?? 6) * scaling,
          decoration: BoxDecoration(
            color: enabled
                ? (compTheme?.trackColor ?? theme.colorScheme.primarySubtle)
                : (compTheme?.disabledTrackColor ?? theme.colorScheme.muted),
            borderRadius: BorderRadius.circular(theme.radiusSm),
          ),
        ),
      ),
    );
  }

  Widget buildThumb(
    BuildContext context,
    BoxConstraints constraints,
    ThemeData theme,
    double value,
    bool focusing,
    ValueChanged<bool> onFocusing,
    bool start,
  ) {
    final theme = Theme.of(context);
    final scaling = theme.scaling;
    final compTheme =
        widget.theme ?? ComponentTheme.maybeOf<SliderTheme>(context);
    value = _snap(value);
    final step = 1 / (widget.divisions ?? 100);
    final up = _move(value + (widget.increaseStep ?? step), start);
    final down = _move(value - (widget.decreaseStep ?? step), start);
    String describe(SliderValue next) =>
        _numberFormat.format(_actual(start ? next.start : next.end));
    final increased = describe(up);
    final decreased = describe(down);
    final current = describe(_currentValue);
    void adjust(bool increase) {
      if (!mounted || !enabled || _dragging) return;
      final model = _liveValue;
      if (model != null) _currentValue = _normalize(model);
      final delta = increase
          ? (widget.increaseStep ?? step)
          : -(widget.decreaseStep ?? step);
      SliderValue advance() {
        final position = _snap(start ? _currentValue.start : _currentValue.end);
        return _move(position + delta, start);
      }
      _select(advance(), stepFromCurrent: advance);
    }

    void onIncrease() => adjust(true);
    void onDecrease() => adjust(false);
    return AnimatedValueBuilder(
      duration: _dragging && widget.divisions == null
          ? Duration.zero
          : kDefaultDuration,
      curve: Curves.easeInOut,
      lerp: lerpDouble,
      value: value,
      builder: (context, value, _) {
        return Positioned(
          left: value! * constraints.maxWidth - 8 * scaling,
          child: Semantics(
            container: true,
            slider: true,
            enabled: enabled,
            value: current,
            increasedValue: increased,
            decreasedValue: decreased,
            onIncrease: enabled ? onIncrease : null,
            onDecrease: enabled ? onDecrease : null,
            child: FocusableActionDetector(
              enabled: enabled,
              onShowFocusHighlight: (showHighlight) {
                onFocusing(showHighlight);
              },
              shortcuts: {
                LogicalKeySet(LogicalKeyboardKey.arrowLeft):
                    const DecreaseSliderValue(),
                LogicalKeySet(LogicalKeyboardKey.arrowRight):
                    const IncreaseSliderValue(),
                LogicalKeySet(LogicalKeyboardKey.arrowUp):
                    const IncreaseSliderValue(),
                LogicalKeySet(LogicalKeyboardKey.arrowDown):
                    const DecreaseSliderValue(),
              },
              actions: {
                IncreaseSliderValue: CallbackAction(
                  onInvoke: (e) {
                    onIncrease();
                    return true;
                  },
                ),
                DecreaseSliderValue: CallbackAction(
                  onInvoke: (e) {
                    onDecrease();
                    return true;
                  },
                ),
              },
              child: Container(
                width: (compTheme?.thumbSize ?? 16) * scaling,
                height: (compTheme?.thumbSize ?? 16) * scaling,
                decoration: BoxDecoration(
                  color: compTheme?.thumbColor ?? theme.colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: focusing
                        ? (enabled
                              ? (compTheme?.thumbFocusedBorderColor ??
                                    theme.colorScheme.ring)
                              : (compTheme?.disabledValueColor ??
                                    theme.colorScheme.mutedForeground))
                        : (enabled
                              ? (compTheme?.thumbBorderColor ??
                                    theme.colorScheme.primary.scaleAlpha(0.5))
                              : (compTheme?.disabledValueColor ??
                                    theme.colorScheme.mutedForeground)),
                    width: focusing ? 2 * scaling : 1 * scaling,
                    strokeAlign: focusing
                        ? BorderSide.strokeAlignOutside
                        : BorderSide.strokeAlignInside,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget buildRangedSlider(
    BuildContext context,
    BoxConstraints constraints,
    ThemeData theme,
  ) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        buildTrackBar(context, constraints, theme),
        if (widget.hintValue != null) buildHint(context, constraints, theme),
        buildTrackValue(context, constraints, theme),
        buildThumb(
          context,
          constraints,
          theme,
          min(_currentValue.start, _currentValue.end),
          _focusing,
          (focusing) {
            setState(() {
              _focusing = focusing;
            });
          },
          true,
        ),
        buildThumb(
          context,
          constraints,
          theme,
          max(_currentValue.start, _currentValue.end),
          _focusingEnd,
          (focusing) {
            setState(() {
              _focusingEnd = focusing;
            });
          },
          false,
        ),
      ],
    );
  }
}
