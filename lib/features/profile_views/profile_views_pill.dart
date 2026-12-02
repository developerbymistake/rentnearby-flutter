import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../outings/outing_nav.dart';
import '../social/a/profile/profile_look.dart';
import '../social/shared/social_me_controller.dart';
import 'profile_views_strings.dart';

/// P1 header pill (mock `.eye`): eye and the profile views count from `/social/me.counts`; opens PV1 / PV2.
class ProfileViewsPill extends StatelessWidget {
  const ProfileViewsPill({super.key});

  static const Key pillKey = ValueKey('profile_views_pill');

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final n = SocialMeController.maybe?.counts.profileViews ?? 0;
      return Tap3D(
        tapKey: pillKey,
        onTap: OutingNav.openProfileViews,
        label: ProfileViewsStrings.pillLabel(n),
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch, scaled: false)),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: DS.sym(h: 14, v: 9),
              decoration: BoxDecoration(color: ProfileLook.dark, borderRadius: DS.circular(20), boxShadow: DS.shadows(Ink3D.whiteBtn)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.visibility_rounded, size: DS.s(18), color: DesignColors.onPrimary),
                  Gap.h(6),
                  Text(n > 99 ? '99+' : '$n', maxLines: 1, style: Ink3D.text(14, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}
