import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../social/shared/social_me_controller.dart';
import 'item_limit_strings.dart';
import 'locked_items_sheet.dart';
import 'plan_limit_look.dart';
import 'plan_limit_widgets.dart';

/// "N plans are locked" (L6): on the Trips tab under the two start cards and on own Profile under the Plus banner.
/// Hidden while nothing is locked; never dismissible while something is.
class LockedItemsBanner extends StatelessWidget {
  const LockedItemsBanner({super.key, this.margin});

  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    if (me == null) return const SizedBox.shrink();
    return Obx(() {
      final l = me.itemLimits;
      if (l.isUnknown || l.lockedTotal == 0) return const SizedBox.shrink();
      return PlanNoteBox(
        key: const ValueKey('locked_items_banner'),
        margin: margin,
        text: l.canUpgrade ? ItemLimitStrings.lockedBanner(l.plans.locked, l.events.locked) : ItemLimitStrings.lockedBannerOverLimit(l.plans.locked, l.events.locked),
        tone: PlanNoteTone.amber,
        icon: NoteIcon.lock,
        actions: [
          if (l.canUpgrade) (ItemLimitStrings.subscribe, LockedItemsSheet.actions.openPlans),
          (ItemLimitStrings.delete, () => LockedItemsSheet.show(context)),
        ],
      );
    });
  }
}
