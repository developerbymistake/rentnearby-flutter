import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../config/app_routes.dart';
import '../../controllers/plan_controller.dart';
import '../../design/design.dart';
import '../../utils/app_toast.dart';
import '../outings/data/outing_errors.dart';
import '../outings/data/outing_repository.dart';
import '../outings/outing_nav.dart';
import '../outings/outing_strings.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_models.dart';
import 'item_limit_strings.dart';
import 'plan_limit_look.dart';

/// Every navigation and write the limit and lock widgets trigger; one seam so tests count taps without routes.
abstract class ItemLimitActions {
  const ItemLimitActions();

  void openPlans();

  Future<void> openManagePlay();

  void openMyItems(ItemKind kind);

  void openSentRequests({ItemKind? kind});

  Future<bool> deleteItem(BuildContext context, String tripId, ItemKind kind);
}

class DefaultItemLimitActions extends ItemLimitActions {
  const DefaultItemLimitActions();

  @override
  void openPlans() => Get.toNamed(AppRoutes.plansBilling);

  @override
  Future<void> openManagePlay() async {
    if (Get.isRegistered<PlanController>()) await Get.find<PlanController>().openManageSubscription();
  }

  @override
  void openMyItems(ItemKind kind) => OutingNav.openMyOutings(tab: MyOutingsTab.mine, kind: kind);

  @override
  void openSentRequests({ItemKind? kind}) => OutingNav.openMyOutings(tab: MyOutingsTab.joined, kind: kind);

  @override
  Future<bool> deleteItem(BuildContext context, String tripId, ItemKind kind) async {
    final yes = await Dialog3D.show<bool>(
      context,
      builder: (c) => Dialog3D(
        tone: PlanLimitLook.action,
        artInside: true,
        titleSize: 22,
        title: ItemLimitStrings.deleteTitle(kind),
        body: ItemLimitStrings.deleteBody(kind),
        primaryLabel: ItemLimitStrings.delete,
        primaryDanger: true,
        onPrimary: () => Navigator.of(c).pop(true),
        secondaryLabel: ItemLimitStrings.cancel,
        onSecondary: () => Navigator.of(c).pop(false),
      ),
    );
    if (yes != true) return false;
    final r = await OutingRepository.instance.delete(tripId);
    switch (r) {
      case OutingOk<void>():
        AppToast.success(ItemLimitStrings.deleted(kind));
        await SocialMeController.maybe?.invalidate();
        return true;
      case OutingErr<void>(:final failure):
        AppToast.error(switch (failure) {
          OutingOffline() => OutingStrings.offlineAction,
          OutingRemoveMembersFirst() => OutingStrings.removeMembersFirstLine(kind),
          _ => ItemLimitStrings.couldNotDelete,
        });
        return false;
    }
  }
}
