import 'dart:async';

import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import '../trip_strings_v2_plan.dart';

typedef TripSnackHandle = ScaffoldFeatureController<SnackBar, SnackBarClosedReason>;

abstract final class TripUndoSnack {
  static const Duration duration = Duration(seconds: 5);

  static ({ScaffoldMessengerState messenger, TripSnackHandle handle})? _live;

  // An action SnackBar that always times out.
  static TripSnackHandle? show(
    ScaffoldMessengerState? messenger,
    String text, {
    required VoidCallback onUndo,
    Duration duration = TripUndoSnack.duration,
    String actionLabel = TripStringsV2Plan.undo,
  }) {
    if (messenger == null || !messenger.mounted) return null;
    messenger.hideCurrentSnackBar();
    final handle = messenger.showSnackBar(
      SnackBar(
        content: Text(text, style: const TextStyle(fontFamily: FitnessAppTheme.fontName)),
        duration: duration,
        persist: false,
        action: SnackBarAction(label: actionLabel, onPressed: onUndo),
      ),
    );
    _live = (messenger: messenger, handle: handle);
    handle.closed.whenComplete(() {
      if (identical(_live?.handle, handle)) _live = null;
    });
    return handle;
  }

  // Context-free, safe from State.dispose().
  static void dismiss() {
    final live = _live;
    if (live == null) return;
    _live = null;
    final m = live.messenger;
    scheduleMicrotask(() {
      if (m.mounted) m.clearSnackBars();
    });
  }
}
