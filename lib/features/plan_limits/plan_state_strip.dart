import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../models/my_plan_model.dart';
import '../owner_core/plan/plan_card_state.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_actions.dart';
import 'item_limit_models.dart';
import 'item_limit_strings.dart';
import 'plan_limit_look.dart';
import 'plan_limit_widgets.dart';
import 'seeker_plan_keys.dart';

enum StripKind { ending, grace, onHold, paused, ended }

/// The one plan-state strip of a Seeker (L8): text, action and tone per state; null = no strip (active, free, trial).
class StripView {
  const StripView(this.kind, this.text, this.action, this.tone);

  final StripKind kind;
  final String text;
  final String action;
  final PlanNoteTone tone;

  static const int endingDays = 7;

  static StripView? of(SeekerItemLimits l, MyPlanModel? me, {DateTime? now}) {
    if (l.isUnknown) return null;
    final p = me?.play;
    final endsAt = p?.expiryAt ?? me?.endsAt;
    switch (l.planState) {
      case PlanCardState.cancelled:
        if (endsAt == null) return null;
        final left = endsAt.difference(now ?? DateTime.now()).inHours / 24;
        final wouldLock = l.womenOnlyOpen || l.plans.used > l.plans.freeLimit || l.events.used > l.events.freeLimit || l.rides.used > l.rides.freeLimit;
        if (left > endingDays || !wouldLock) return null;
        return StripView(StripKind.ending, ItemLimitStrings.stripEnds(ItemLimitStrings.date(endsAt)), ItemLimitStrings.resubscribe, PlanNoteTone.amber);
      case PlanCardState.grace:
        return const StripView(StripKind.grace, ItemLimitStrings.stripGrace, ItemLimitStrings.fixPayment, PlanNoteTone.red);
      case PlanCardState.onHold:
        return p?.paused == true
            ? const StripView(StripKind.paused, ItemLimitStrings.stripPaused, ItemLimitStrings.resume, PlanNoteTone.amber)
            : const StripView(StripKind.onHold, ItemLimitStrings.stripOnHold, ItemLimitStrings.fixPayment, PlanNoteTone.red);
      case PlanCardState.ended:
        return l.canUpgrade ? const StripView(StripKind.ended, ItemLimitStrings.stripEnded, ItemLimitStrings.getPlus, PlanNoteTone.grey) : null;
      default:
        return null;
    }
  }
}

/// Placed on the Trips tab under the two start cards and on own Profile under the Plus banner (never "Home" for a Seeker).
class PlanStateStrip extends StatelessWidget {
  const PlanStateStrip({super.key, this.margin});

  final EdgeInsets? margin;

  static ItemLimitActions actions = const DefaultItemLimitActions();

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    if (me == null) return const SizedBox.shrink();
    return Obx(() {
      final plans = SeekerPlanKeys.plans;
      final seeker = plans == null ? null : (plans.myPlan.value.featureKey == SeekerPlanKeys.featureKey ? plans.myPlan.value : null);
      final v = StripView.of(me.itemLimits, seeker);
      if (v == null) return const SizedBox.shrink();
      return PlanStripRow(
        key: ValueKey('plan_strip_${v.kind.name}'),
        margin: margin,
        text: v.text,
        action: v.action,
        tone: v.tone,
        onTap: v.kind == StripKind.ended ? actions.openPlans : actions.openManagePlay,
      );
    });
  }
}
