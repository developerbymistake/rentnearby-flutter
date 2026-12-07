import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../social/shared/social_me_controller.dart';
import 'item_limit_models.dart';
import 'item_limit_strings.dart';
import 'locked_items_sheet.dart';
import 'plan_limit_look.dart';
import 'plan_limit_widgets.dart';

/// "N plans are locked" (L6): on the Trips tab under the two start cards and on own Profile under the Plus banner.
/// Hidden while nothing is locked; never dismissible while something is.
class LockedItemsBanner extends StatelessWidget {
  const LockedItemsBanner({super.key, this.margin, this.kind});

  final EdgeInsets? margin;
  final ItemKind? kind;

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    if (me == null) return const SizedBox.shrink();
    return Obx(() {
      final l = me.itemLimits;
      int of(ItemKind k) => kind == null || kind == k ? l.of(k).locked : 0;
      final plans = of(ItemKind.plan);
      final events = of(ItemKind.event);
      final rides = of(ItemKind.ride);
      if (l.isUnknown || plans + events + rides == 0) return const SizedBox.shrink();
      return PlanLockedBox(
        key: const ValueKey('locked_items_banner'),
        margin: margin,
        text: l.canUpgrade ? ItemLimitStrings.lockedBanner(plans, events, rides) : ItemLimitStrings.lockedBannerOverLimit(plans, events, rides),
        actions: [
          if (l.canUpgrade) (ItemLimitStrings.subscribe, PlanLimitLook.link, LockedItemsSheet.actions.openPlans),
          (ItemLimitStrings.delete, PlanLimitLook.deleteInk, () => LockedItemsSheet.show(context, kind: kind)),
        ],
      );
    });
  }
}
