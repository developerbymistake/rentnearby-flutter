import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../utils/app_toast.dart';
import '../face/face_gate.dart';
import '../face/face_gate_strings.dart';
import '../outings/data/outing_errors.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_actions.dart';
import 'item_limit_models.dart';
import 'item_limit_sheet.dart';
import 'item_limit_strings.dart';
import 'plus_gate.dart';

abstract final class ItemLimitGate {
  static ItemLimitActions actions = const DefaultItemLimitActions();

  /// Test seam; production reads the cached `/social/me.limits` (no HTTP call on the hot path, the server enforces).
  static SeekerItemLimits Function() limits = _fromMe;

  static LimitFacts Function() facts = LimitFacts.read;

  static bool _checking = false;

  static SeekerItemLimits _fromMe() => SocialMeController.maybe?.itemLimits ?? SeekerItemLimits.unknown;

  @visibleForTesting
  static void debugReset() {
    actions = const DefaultItemLimitActions();
    limits = _fromMe;
    facts = LimitFacts.read;
    _checking = false;
  }

  /// true = open the create flow; false = the limit sheet was shown (or a check is already running).
  static Future<bool> ensureCanCreate(ItemKind kind, [BuildContext? context]) async {
    if (_checking) return false;
    _checking = true;
    try {
      if (!await FaceGate.ensure(FaceGateReason.create(kind), context))
        return false;
      final l = limits();
      if (l.isUnknown || !l.reached(kind)) return true;
      final ctx = context ?? Get.context;
      if (ctx == null || !ctx.mounted) return true;
      await ItemLimitSheet.show(ctx, LimitData.fromLimits(kind, l), facts: facts(), actions: actions);
      return false;
    } finally {
      _checking = false;
    }
  }

  /// A server refusal by wire type; true when this lane showed something for it. [kind] words the toasts and picks the requests page.
  static Future<bool> handleRefusal(String type, Map<String, dynamic> data, {BuildContext? context, ItemKind kind = ItemKind.plan}) =>
      handleFailure(OutingFailure.fromRefusal(type: type, status: 0, data: data), context: context, kind: kind, data: data);

  static Future<bool> handleFailure(OutingFailure f, {BuildContext? context, ItemKind kind = ItemKind.plan, Map<String, dynamic> data = const {}}) async {
    final ctx = context ?? Get.context;
    switch (f) {
      case OutingLimitReached(data: final d):
        SocialMeController.maybe?.invalidate();
        if (ctx == null || !ctx.mounted) return false;
        await ItemLimitSheet.show(ctx, d, facts: facts(), actions: actions);
        return true;
      case OutingLocked(data: final d):
        AppToast.info(ItemLimitStrings.lockedToast(d.kind));
        SocialMeController.maybe?.invalidate();
        return true;
      case OutingReadOnlyFailure():
        AppToast.info(ItemLimitStrings.readOnlyShort(kind));
        return true;
      case OutingPlusRequired(data: final d):
        if (ctx == null || !ctx.mounted) return false;
        await PlusGate.show(ctx, d.feature.isEmpty ? PlusFeatures.womenOnly : d.feature,
            data: {'canUpgrade': d.canUpgrade, if (d.planStateWire.isNotEmpty) 'planState': d.planStateWire});
        return true;
      case OutingJoinLimit():
        if (ctx == null || !ctx.mounted) return false;
        await PlusGate.show(ctx, PlusFeatures.joinRequests, data: data.isEmpty ? _joinData(f) : data, kind: kind);
        return true;
      case OutingNewChatLimit():
        if (ctx == null || !ctx.mounted) return false;
        await PlusGate.show(ctx, PlusFeatures.newChats, data: data.isEmpty ? _chatData(f) : data);
        return true;
      case OutingFaceVerifyRequired():
        return FaceGate.handleRefusal(
          f,
          FaceGateReason.create(kind),
          context: ctx,
        );
      default:
        return false;
    }
  }

  static Map<String, dynamic> _joinData(OutingJoinLimit f) => {'open': f.data.open, 'max': f.data.max, 'canUpgrade': f.data.canUpgrade};

  static Map<String, dynamic> _chatData(OutingNewChatLimit f) => {
        'limit': f.data.limit,
        'used': f.data.used,
        'canUpgrade': f.data.canUpgrade,
        if (f.data.availableAt != null) 'availableAt': f.data.availableAt!.toUtc().toIso8601String(),
      };
}
