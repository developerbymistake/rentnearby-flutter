import 'package:flutter/material.dart';

import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../buddy/sharing/widgets/trip_delete_flow.dart';
import '../../social/shared/social_me_controller.dart';
import '../controllers/my_outings_controller.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/page_seams.dart';

/// Delete from a locked card (S7): one confirm, then the server delete; members still in = the C5d dialog.
abstract final class OutingDeleteFlow {
  static bool _busy = false;

  static Future<bool> run(BuildContext context, Outing o, {OutingRepository? repository}) async {
    if (_busy) return false;
    _busy = true;
    try {
      final ok = await Dialog3D.show<bool>(
        context,
        builder: (c) => Dialog3D(
          tone: OutingLook.tone(o.kind),
          art: ListingArt.warning,
          title: OutingStrings.deleteTitle(o.kind),
          body: OutingStrings.deleteLine,
          primaryLabel: OutingStrings.delete,
          primaryDanger: true,
          onPrimary: () => Navigator.of(c).pop(true),
          secondaryLabel: OutingStrings.cancel,
          onSecondary: () => Navigator.of(c).pop(false),
        ),
      );
      if (ok != true || !context.mounted) return false;
      final r = await (repository ?? OutingRepository.instance).delete(o.tripId);
      if (!context.mounted) return false;
      switch (r) {
        case OutingOk<void>():
          MyOutingsController.maybe?.removeLocal(o.tripId);
          await SocialMeController.maybe?.invalidate();
          return true;
        case OutingErr<void>(:final failure):
          if (failure is OutingRemoveMembersFirst) {
            await PageSeams.removeMembersFirst(context, o.kind);
          } else if (failure is OutingNotFound) {
            MyOutingsController.maybe?.removeLocal(o.tripId);
            return true;
          } else if (failure.type == OutingErrorTypes.tripHasOpenBalances) {
            await TripDeleteFlow.settleFirst(context, o.tripId, const []);
          } else if (failure is OutingOffline && !failure.slow) {
            AppToast.error(OutingStrings.offlineAction);
          } else {
            ErrorMessages.show(failure, action: ErrorAction.delete, kind: o.kind, fallback: OutingStrings.failed);
          }
          return false;
      }
    } finally {
      _busy = false;
    }
  }
}
