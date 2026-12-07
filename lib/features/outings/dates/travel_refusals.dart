import '../../../utils/app_toast.dart';
import '../../plan_limits/item_limit_gate.dart';
import '../../rides/page/ride_page_strings.dart';
import '../data/outing_errors.dart';
import '../models/outing_models.dart';
import '../outing_strings.dart';
import 'travel_strings.dart';

/// One mapping of a travel / taxi / stay refusal to the UI, for the outing write gate and the date rules.
abstract final class TravelRefusals {
  static void show(OutingFailure f, {OutingKind kind = OutingKind.plan}) {
    switch (f) {
      case OutingLocked(:final data):
        ItemLimitGate.handleRefusal(OutingErrorTypes.itemLockedByPlan, <String, dynamic>{
          'kind': data.kind.wire,
          'canUpgrade': data.canUpgrade,
          'planState': data.planStateWire,
          'lockReason': ?data.lockReason?.wire,
        });
      case OutingReadOnlyFailure(:final completed):
        AppToast.info(completed ? OutingStrings.hasEnded(kind) : OutingStrings.readOnly(kind));
      case OutingDatesRefused(:final type) when type == OutingErrorTypes.taxiNotForRides:
        AppToast.info(RidePageStrings.noTaxi);
      case OutingDatesRefused(:final type) when type == OutingErrorTypes.planLocked:
        AppToast.warning(TravelStrings.planLocked);
      case OutingDatesRefused(:final type) when type == OutingErrorTypes.dayInPast || type == OutingErrorTypes.tripDatesInvalid:
        AppToast.warning(TravelStrings.pastStart);
      case OutingVersionConflict():
        AppToast.warning(TravelStrings.changedElsewhere);
      case OutingOffline():
        AppToast.error(TravelStrings.offline);
      default:
        AppToast.error(TravelStrings.saveFailed);
    }
  }

  /// Before a taxi or stay flow: the owner of a locked outing sees the limit sheet, others the read-only line.
  static bool blocked(Outing o) {
    if (o.isLocked) {
      ItemLimitGate.handleRefusal(OutingErrorTypes.itemLockedByPlan, <String, dynamic>{
        'kind': o.kind.wire,
        'lockReason': ?o.lockReason?.wire,
      });
      return true;
    }
    if (o.isCompleted) {
      AppToast.info(OutingStrings.hasEnded(o.kind));
      return true;
    }
    if (o.isReadOnly || !o.isOwner) {
      AppToast.info(OutingStrings.readOnly(o.kind));
      return true;
    }
    return false;
  }
}
