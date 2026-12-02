import 'package:get/get.dart';

import '../../buddy/shared/buddy_json.dart';
import '../../plan_limits/item_limit_gate.dart';
import '../data/outing_errors.dart';
import '../models/outing_models.dart';
import '../outing_nav.dart';
import '../outing_route_names.dart';

/// The two limit seams of the create flow (LANES 2.4, owner APP-6), in one place.
abstract final class CreateLimits {
  /// Entry of both start cards (and E1c "Make a plan"): the gate reads the cached `/social/me.limits`, never the network.
  static Future<bool> ensureCanCreate(OutingKind kind) => ItemLimitGate.ensureCanCreate(kind);

  /// Limit, lock and Plus refusals of `POST /trips` go to the limit sheet; the draft and its `clientTripId` stay.
  static Future<void> handle(OutingFailure f) async {
    final data = dataOf(f);
    if (data == null) return;
    await ItemLimitGate.handleRefusal(f.type!, data);
  }

  static bool handles(OutingFailure f) => dataOf(f) != null;

  static Map<String, dynamic>? dataOf(OutingFailure f) => switch (f) {
        OutingLimitReached(:final data) => {
            'kind': data.kind.wire,
            'limit': data.limit,
            'used': data.used,
            'locked': data.locked,
            'freeLimit': data.freeLimit,
            'paidLimit': data.paidLimit,
            'canUpgrade': data.canUpgrade,
            'planState': data.planStateWire,
            'endsAt': ?BuddyJson.timeText(data.endsAt),
          },
        OutingLocked(:final data) => {
            'kind': data.kind.wire,
            'canUpgrade': data.canUpgrade,
            'planState': data.planStateWire,
            'lockReason': ?data.lockReason?.wire,
          },
        OutingPlusRequired(:final data) => {'feature': data.feature, 'canUpgrade': data.canUpgrade, 'planState': data.planStateWire},
        _ => null,
      };
}

/// Opens the create flow behind the limit gate (Trips tab start cards; APP-2 calls this).
abstract final class OutingCreateEntry {
  static Future<void> start(OutingKind kind) async {
    if (await CreateLimits.ensureCanCreate(kind)) await OutingNav.openCreate<void>(kind);
  }

  /// E1c: the event flow is replaced by the plan flow.
  static Future<void> switchTo(OutingKind kind) async {
    if (await CreateLimits.ensureCanCreate(kind)) await Get.offNamed<void>(OutingRouteNames.create, arguments: {OutingRouteArgs.kind: kind.wire});
  }
}
