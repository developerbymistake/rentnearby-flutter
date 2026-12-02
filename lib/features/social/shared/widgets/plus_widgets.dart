import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../design/design.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../owner_core/plan/plan_card_state.dart';
import '../../../plan_limits/plan_limit_look.dart';
import '../../../plan_limits/plus_gate.dart';
import '../../../plan_limits/seeker_plan_keys.dart';
import '../social_error_types.dart';
import '../social_me_controller.dart';

abstract final class PlusBannerStrings {
  static const String title = 'Upgrade to Bakhli Plus';
  static const String line = 'Unlock all features and connect without limits';
  static const String seePlus = 'See Plus';
}

/// The dark "Upgrade to Bakhli Plus" banner (`.plusb`, frame P1); hidden for a Plus user, when Plus is not on sale, and while on hold or paused (the L8 strip says Fix payment / Resume).
class PlusBanner extends StatefulWidget {
  const PlusBanner({super.key, this.from = 'profile'});

  final String from;

  @override
  State<PlusBanner> createState() => _PlusBannerState();
}

class _PlusBannerState extends State<PlusBanner> {
  @override
  void initState() {
    super.initState();
    final plans = SeekerPlanKeys.plans;
    if (plans != null && plans.catalog.value == null) plans.loadCatalog();
  }

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    if (me == null) return const SizedBox.shrink();
    return Obx(() {
      final l = me.itemLimits;
      if (l.isUnknown || me.plus.isPlus || !l.canUpgrade || l.planState == PlanCardState.onHold) return const SizedBox.shrink();
      return const _BannerCard();
    });
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard();

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 360;
    return Padding(
      padding: DS.insets(l: 20, t: 24, r: 20),
      child: Tap3D(
        onTap: () => Get.toNamed(AppRoutes.plansBilling),
        label: '${PlusBannerStrings.title}. ${PlusBannerStrings.line}',
        exclude: true,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              key: const ValueKey('plus_banner'),
              width: double.infinity,
              constraints: BoxConstraints(minHeight: DS.s(96)),
              padding: DS.insets(l: narrow ? 92 : 108, t: 16, r: 18, b: 14),
              decoration: BoxDecoration(gradient: PlanLimitLook.plus.gradient, borderRadius: PlanLimitLook.notched(34), boxShadow: PlanLimitLook.glow(PlanLimitLook.plus)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(PlusBannerStrings.title, style: Ink3D.text(17, FontWeight.w700, PlanLimitLook.gold, letterSpacing: 0)),
                  Gap.v(3),
                  Text(PlusBannerStrings.line, style: Ink3D.text(12, FontWeight.w400, Colors.white.withValues(alpha: Alpha.v92), height: 1.4, letterSpacing: 0)),
                ],
              ),
            ),
            Positioned(left: DS.s(12), top: DS.s(-14), child: ExcludeSemantics(child: Art3D(asset: ListingArt.crown, size: narrow ? 72 : 86, shadowAlpha: 0.4))),
          ],
        ),
      ),
    );
  }
}

class PlusLockLine extends StatelessWidget {
  const PlusLockLine({super.key, required this.text, required this.from});

  final String text;
  final String from;

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    final canUpgrade = me == null || me.itemLimits.isUnknown || me.itemLimits.canUpgrade;
    return Padding(
      padding: DS.gapInsets(t: 6, b: 6),
      child: Row(
        children: [
          Icon(Icons.lock_rounded, size: DS.s(16), color: BuddyLook.greyText),
          Gap.h(6),
          Expanded(child: Text(text, style: Ink3D.text(12.5, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0, height: 1.4))),
          if (canUpgrade)
            Tap3D(
              key: const ValueKey('plus_lock_see_plus'),
              onTap: () => Get.toNamed(AppRoutes.plansBilling),
              label: PlusBannerStrings.seePlus,
              exclude: true,
              child: Padding(
                padding: DS.sym(h: 8, v: 6),
                child: Text(PlusBannerStrings.seePlus, style: Ink3D.text(13, FontWeight.w700, BuddyLook.indigoText, letterSpacing: 0)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Kept entry for the chat and join callers: every Plus refusal opens the one [PlusGate] sheet.
abstract final class PlusSheets {
  static const Set<String> _types = {
    SocialErrorTypes.joinRequestLimit,
    SocialErrorTypes.newChatLimit,
    SocialErrorTypes.plusRequired,
  };

  static bool handles(String? errorType) => errorType != null && _types.contains(errorType);

  static String featureFor(String errorType, Map<String, dynamic> data) => switch (errorType) {
        SocialErrorTypes.joinRequestLimit => PlusFeatures.joinRequests,
        SocialErrorTypes.newChatLimit => PlusFeatures.newChats,
        SocialErrorTypes.plusRequired => (data['feature'] is String && (data['feature'] as String).isNotEmpty) ? data['feature'] as String : PlusFeatures.womenOnly,
        _ => PlusFeatures.groupChat,
      };

  static Future<void> limitReached(BuildContext context,
      {required String errorType, Map<String, dynamic> data = const {}, String from = 'limit', String? title, String? line}) {
    final quiet = SocialMeController.maybe?.invalidate();
    return PlusGate.show(context, featureFor(errorType, data), data: data, title: title, line: line).whenComplete(() => quiet);
  }
}
