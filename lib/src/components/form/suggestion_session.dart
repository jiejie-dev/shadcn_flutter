import 'dart:async';

import 'package:flutter/widgets.dart';

/// Marker for the built-in keyed variant. Custom feature states must never
/// receive a different feature subclass as a result of source switching.
abstract interface class KeyedSuggestionFeature {}

/// The query owned by a text field feature and its corresponding popup.
class SuggestionSession extends ValueNotifier<List<String>> {
  /// Starts with no active request or selected suggestion.
  SuggestionSession() : super(const []);

  /// Associates the popup with its field, even inside nested features.
  final key = GlobalKey();
  int _generation = 0;

  /// Escape may dismiss a request before its first result arrives.
  bool pending = false;

  /// Prevents an accepted edit from triggering another request.
  bool accepting = false;
  bool Function()? _current;

  /// Only the current text and the latest result may be applied.
  bool accepts(List<String> items) =>
      identical(items, value) && (_current?.call() ?? false);

  /// Invalidates outstanding work and dismisses the visible list.
  void clear() {
    _generation++;
    pending = false;
    _current = null;
    value = const [];
  }

  /// A replacement callback can run application code. Defer it until the
  /// current build has finished, but reject old completions immediately.
  void refresh(VoidCallback callback, {bool retryEmpty = false}) {
    // Empty or failed queries retain their identity. Dismissal, focus loss
    // and programmatic edits clear it and must not reopen the popup.
    if (!pending && value.isEmpty && (!retryEmpty || _current == null)) return;
    final generation = ++_generation;
    _current = null;
    pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_generation == generation) callback();
    });
  }

  /// Hides prior suggestions immediately, including during async lookup.
  void query(
    FutureOr<Iterable<String>> Function() fetch,
    bool Function() current, {
    bool refreshing = false,
  }) {
    final generation = ++_generation;
    _current = current;
    pending = true;
    // Notify even when the previous list was empty so Escape is bound.
    if (!refreshing) value = <String>[];
    void complete(Iterable<String> items) {
      if (generation != _generation) return;
      List<String> suggestions;
      try {
        suggestions = current() ? items.toList() : const [];
      } catch (_) {
        // Lazy providers can fail when their results are enumerated.
        suggestions = const [];
      }
      if (generation != _generation) return;
      pending = false;
      value = suggestions;
    }

    final FutureOr<Iterable<String>> result;
    try {
      result = fetch();
    } catch (_) {
      // Treat immediate and asynchronous provider failures alike.
      complete(const []);
      return;
    }
    if (result is Future<Iterable<String>>) {
      if (refreshing && generation == _generation) value = <String>[];
      result.then(complete, onError: (Object _) => complete(const []));
    } else {
      complete(result);
    }
  }

  @override
  void dispose() {
    _generation++;
    _current = null;
    super.dispose();
  }
}
