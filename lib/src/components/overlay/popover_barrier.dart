import 'package:flutter/widgets.dart';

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
