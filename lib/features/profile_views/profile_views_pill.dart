import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../outings/outing_nav.dart';
import '../social/shared/social_me_controller.dart';
import 'profile_views_strings.dart';

/// P1 header pill (mock `.eye`): eye and the profile views count from `/social/me.counts`; opens PV1 / PV2.
class ProfileViewsPill extends StatelessWidget {
  const ProfileViewsPill({super.key, this.onDark = false});

  /// On the photo cover: the white button shadow, like the gear beside it.
  final bool onDark;

  static const Key pillKey = ValueKey('profile_views_pill');
  static const Key boxKey = ValueKey('profile_views_pill_box');

  /// The eye art at three quarters of the header icon art; the pill and the gear keep their size.
  static const double _eyeShare = 0.75;

  @override
  Widget build(BuildContext context) {
    final height = DS.s(HeaderButton3D.size, scaled: false);
    final art = DS.s(HeaderButton3D.art * _eyeShare, scaled: false);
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
              key: boxKey,
              height: height,
              padding: EdgeInsets.symmetric(horizontal: DS.s(12, scaled: false)),
              decoration: BoxDecoration(
                color: DesignColors.surface,
                borderRadius: BorderRadius.circular(height / 2),
                boxShadow: DS.shadows(onDark ? Ink3D.whiteBtn : Ink3D.softShadow, scaled: false),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(ListingArt.profileViews, width: art, height: art, fit: BoxFit.contain, filterQuality: FilterQuality.high),
                  Gap.h(6),
                  Text(n > 99 ? '99+' : '$n', maxLines: 1, style: Ink3D.text(14, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0, scaled: false)),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}
