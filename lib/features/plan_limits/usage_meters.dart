import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../social/shared/social_me_controller.dart';
import 'item_limit_models.dart';
import 'item_limit_strings.dart';
import 'plan_limit_look.dart';

/// "Plans 3 of 4 / Events 1 of 2 / Bike Rides 0 of 1" (`.use`, frames S1b, S2-S5b), from `/social/me.limits`; lives on Plans & Billing only.
class UsageMeters extends StatelessWidget {
  const UsageMeters({super.key, this.limits});

  /// Fixed numbers for a test or a golden; null reads [SocialMeController].
  final SeekerItemLimits? limits;

  @override
  Widget build(BuildContext context) {
    final fixed = limits;
    if (fixed != null) return _card(fixed);
    final me = SocialMeController.maybe;
    if (me == null) return const SizedBox.shrink();
    return Obx(() => _card(me.itemLimits));
  }

  Widget _card(SeekerItemLimits l) {
    if (l.isUnknown) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('usage_meters'),
      margin: DS.insets(l: 20, t: 12, r: 20),
      padding: DS.insets(l: 16, t: 12, r: 16, b: 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(22), boxShadow: PlanLimitLook.softCard),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _meter(ItemLimitStrings.rowPlans, l.plans),
          Gap.v(10),
          _meter(ItemLimitStrings.rowEvents, l.events),
          Gap.v(10),
          _meter(ItemLimitStrings.rowRides, l.rides),
        ],
      ),
    );
  }

  Widget _meter(String label, KindLimit k) {
    final value = k.locked > 0 ? ItemLimitStrings.usageLocked(k.used, k.limit, k.locked) : ItemLimitStrings.usage(k.used, k.limit);
    final fraction = k.limit <= 0 ? 0.0 : (k.used / k.limit).clamp(0.0, 1.0);
    final full = k.locked > 0;
    return Semantics(
      label: '$label, $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Ink3D.text(13, FontWeight.w400, PlanLimitLook.label, letterSpacing: 0)),
              Gap.h(10),
              Expanded(child: Text(value, textAlign: TextAlign.end, style: Ink3D.text(13, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
            ],
          ),
          Gap.v(6),
          ClipRRect(
            borderRadius: DS.circular(4),
            child: SizedBox(
              height: DS.s(7),
              child: Stack(children: [
                const Positioned.fill(child: ColoredBox(color: PlanLimitLook.barTrack)),
                Positioned.fill(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: full ? 1 : fraction,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: full ? PlanLimitLook.barFull : null,
                        gradient: full ? null : PlanLimitLook.action.gradient,
                        borderRadius: DS.circular(4),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
