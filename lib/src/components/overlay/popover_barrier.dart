import 'package:shadcn_flutter/shadcn_flutter.dart';

/// Returns the launch widget size independently of the popup position.
Size? anchorBoxSize(BuildContext context) {
  final box = context.findRenderObject();
  return box is RenderBox && box.hasSize ? box.size : null;
}

/// Paints the configured modal cutout without intercepting pointer events.
WidgetBuilder withPopoverBarrier(
  WidgetBuilder builder,
  bool modal,
  OverlayBarrier? barrier,
) {
  if (!modal || barrier == null) return builder;
  return (context) => ModalBackdrop(
    modal: true,
    surfaceClip: ModalBackdrop.shouldClipSurface(
      Theme.of(context).surfaceOpacity,
    ),
    borderRadius: barrier.borderRadius,
    padding: barrier.padding,
    barrierColor: barrier.barrierColor,
    child: builder(context),
  );
}

/// Both handlers mount the barrier below the content. With passthrough
/// enabled, observe pointer-down without joining the gesture arena.
OverlayEntry? createPopoverBarrier({
  required bool modal,
  required bool consumeOutsideTaps,
  required VoidCallback? dismiss,
}) {
  if (!modal) return null;
  return OverlayEntry(
    builder: (_) => consumeOutsideTaps
        ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: dismiss)
        : Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => dismiss?.call(),
          ),
  );
}
