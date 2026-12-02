import 'package:flutter/widgets.dart';

import '../../plan_limits/item_limit_gate.dart';
import '../data/outing_errors.dart';

typedef OutingLimitHandler = Future<void> Function(BuildContext context, OutingFailure failure);

/// Trigger side of the limit and Plus sheets of this lane (L10 / L10b join requests, L11 new chats, Plus features). The sheets
/// are APP-6's (`ItemLimitGate.handleFailure` -> `PlusGate`); [handler] is a test seam only.
abstract final class OutingLimitPrompt {
  static OutingLimitHandler handler = _gate;

  static Future<void> _gate(BuildContext context, OutingFailure f) => ItemLimitGate.handleFailure(f, context: context);

  static void debugReset() => handler = _gate;

  static bool handles(OutingFailure f) =>
      f is OutingJoinLimit || f is OutingNewChatLimit || f is OutingPlusRequired || f is OutingLimitReached || f is OutingLocked;

  /// Opens the sheet for [f]; false when [f] is not a limit or Plus refusal (the caller shows its own line).
  static Future<bool> show(BuildContext context, OutingFailure f) async {
    if (!handles(f)) return false;
    if (context.mounted) await handler(context, f);
    return true;
  }
}
