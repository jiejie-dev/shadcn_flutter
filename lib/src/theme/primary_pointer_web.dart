import 'package:web/web.dart' as web;

/// The primary pointer remains stable during window resizing and incidental
/// mouse or touch events. Fall back to the platform when no pointer is known.
final bool? primaryPointerIsCoarse =
    web.window.matchMedia('(pointer: coarse)').matches
    ? true
    : web.window.matchMedia('(pointer: fine)').matches
    ? false
    : null;
