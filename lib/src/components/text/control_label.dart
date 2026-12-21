import 'dart:math';

import 'package:flutter/rendering.dart' show BoxParentData, RenderShiftedBox;

import '../../../shadcn_flutter.dart';

/// Trim outer leading only in controls. Explicit Text overrides still win.
const controlTextHeight = TextHeightBehavior(
  applyHeightToFirstAscent: false,
  applyHeightToLastDescent: false,
);

/// Keep a stable slot for text. Composite content retains its own layout.
/// Pass [label] when an alignment widget separates the slot from the text.
class ControlLabel extends StatelessWidget {
  /// The aligned control content.
  final Widget child;

  /// Original label before applying the control’s own alignment.
  final Widget? label;

  /// Creates a control-scoped text layout.
  const ControlLabel({super.key, required this.child, this.label});

  @override
  Widget build(BuildContext context) {
    Widget value = label ?? child;
    // A modifier can decorate arbitrary widgets, including LayoutBuilder.
    // Only text can safely be probed for its unwrapped line metrics.
    while (value is WrappedText) {
      value = value.child;
    }
    if (value is Icon) return child;
    return DefaultTextHeightBehavior(
      textHeightBehavior: controlTextHeight,
      child: value is Text
          ? _LabelSlot(
              label: value,
              child: label != null
                  ? child
                  : Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: 1,
                      heightFactor: 1,
                      child: child,
                    ),
            )
          : child,
    );
  }
}

// Keep the original line slot for intrinsic sizing. In a tight control the
// label can use the vertical padding equally on both sides, instead of having
// its paragraph truncated from the bottom while retaining the original baseline.
class _LabelSlot extends SingleChildRenderObjectWidget {
  final Text label;
  const _LabelSlot({required this.label, required super.child});

  double _lineHeight(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(label.style);
    final scaler = label.textScaler ?? MediaQuery.textScalerOf(context);
    return scaler.scale(style.fontSize ?? 14) * (style.height ?? 1);
  }

  @override
  _RenderLabelSlot createRenderObject(BuildContext context) =>
      _RenderLabelSlot(_lineHeight(context));

  @override
  void updateRenderObject(BuildContext context, _RenderLabelSlot renderObject) {
    renderObject.lineHeight = _lineHeight(context);
  }
}

class _RenderLabelSlot extends RenderShiftedBox {
  _RenderLabelSlot(this._lineHeight) : super(null);

  double _lineHeight;
  set lineHeight(double value) {
    if (_lineHeight == value) return;
    _lineHeight = value;
    markNeedsLayout();
  }

  BoxConstraints _inner(BoxConstraints outer) {
    // A font's ascent and descent can exceed the nominal line height, notably
    // for Arabic. Measure at unbounded width so wrapping cannot inflate the slot.
    final available = outer.hasBoundedHeight
        ? max(outer.maxHeight, computeMaxIntrinsicHeight(double.infinity))
        : outer.maxHeight;
    return outer.copyWith(
      minHeight: max(outer.minHeight, _lineHeight),
      maxHeight: available,
    );
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      max(_lineHeight, super.computeMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      max(_lineHeight, super.computeMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(child!.getDryLayout(_inner(constraints)));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final inner = _inner(constraints);
    final value = child!.getDryBaseline(inner, baseline);
    if (value == null) return null;
    final height = child!.getDryLayout(inner).height;
    return value + (constraints.constrainHeight(height) - height) / 2;
  }

  @override
  void performLayout() {
    final label = child!..layout(_inner(constraints), parentUsesSize: true);
    size = constraints.constrain(label.size);
    (label.parentData! as BoxParentData).offset = Offset(
      0,
      (size.height - label.size.height) / 2,
    );
  }
}

/// Single-line fields can borrow vertical padding when a parent sets a tight
/// height. Keep the horizontal insets and the ratio of asymmetric insets.
class ControlPadding extends SingleChildRenderObjectWidget {
  /// Preferred insets before fitting the field to its parent.
  final EdgeInsets padding;

  /// Creates adaptive padding for a single-line editor.
  const ControlPadding({
    super.key,
    required this.padding,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderControlPadding(padding);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderControlPadding).padding = padding;
  }
}

class _RenderControlPadding extends RenderShiftedBox {
  _RenderControlPadding(this._padding) : super(null);
  EdgeInsets _padding;
  set padding(EdgeInsets value) {
    if (_padding == value) return;
    _padding = value;
    markNeedsLayout();
  }

  BoxConstraints _inner(BoxConstraints outer) => outer
      .deflate(EdgeInsets.only(left: _padding.left, right: _padding.right))
      .copyWith(minHeight: 0);

  Size _size(BoxConstraints outer, Size content) =>
      outer.constrain(_padding.inflateSize(content));

  double _top(double extra) => _padding.vertical == 0
      ? extra / 2
      : extra * _padding.top / _padding.vertical;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _padding.vertical +
      super.computeMinIntrinsicHeight(max(0, width - _padding.horizontal));
  @override
  double computeMaxIntrinsicHeight(double width) =>
      _padding.vertical +
      super.computeMaxIntrinsicHeight(max(0, width - _padding.horizontal));
  @override
  double computeMinIntrinsicWidth(double height) =>
      _padding.horizontal +
      super.computeMinIntrinsicWidth(max(0, height - _padding.vertical));
  @override
  double computeMaxIntrinsicWidth(double height) =>
      _padding.horizontal +
      super.computeMaxIntrinsicWidth(max(0, height - _padding.vertical));

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      _size(constraints, child!.getDryLayout(_inner(constraints)));

  @override
  double? computeDryBaseline(
    BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final inner = _inner(constraints);
    final value = child!.getDryBaseline(inner, baseline);
    if (value == null) return null;
    final content = child!.getDryLayout(inner);
    return value + _top(_size(constraints, content).height - content.height);
  }

  @override
  void performLayout() {
    final content = child!..layout(_inner(constraints), parentUsesSize: true);
    size = _size(constraints, content.size);
    (content.parentData! as BoxParentData).offset = Offset(
      _padding.left,
      _top(size.height - content.size.height),
    );
  }
}
