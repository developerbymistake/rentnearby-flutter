import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_routes.dart';
import '../../../config/app_tabs.dart';
import '../../../controllers/auth_controller.dart';
import '../../../design/design.dart';
import '../../outings/outing_nav.dart';
import '../../social/a/profile/profile_look.dart';
import '../../social/shared/social_me_controller.dart';
import '../../trip/enquiries/my_enquiry_count_controller.dart';
import 'explore_strings.dart';

/// The white card under the Home search: Requests, Enquiries and Jobs (Jobs only while jobs browsing is on).
class HomeStatsCard extends StatefulWidget {
  const HomeStatsCard({super.key});

  static const Key cardKey = ValueKey('home_stats_card');
  static const Key requestsKey = ValueKey('home_stats_requests');
  static const Key enquiriesKey = ValueKey('home_stats_enquiries');
  static const Key jobsKey = ValueKey('home_stats_jobs');
  static const Key requestsPlusKey = ValueKey('home_stats_requests_plus');

  /// The header bell's icon size (real dp).
  static const double iconSize = 28;

  /// Home opened: the friend requests and the enquiry offers are asked again.
  static void refreshCounts() {
    unawaited(SocialMeController.maybe?.refreshQuiet());
    unawaited(MyEnquiryCountController.maybe?.refresh());
  }

  @override
  State<HomeStatsCard> createState() => _HomeStatsCardState();
}

class _HomeStatsCardState extends State<HomeStatsCard> {
  final AuthController? _auth = Get.isRegistered<AuthController>() ? Get.find<AuthController>() : null;
  Worker? _tabWorker;

  @override
  void initState() {
    super.initState();
    final auth = _auth;
    if (auth != null) {
      _tabWorker = ever<int>(auth.tabIndex, (i) {
        if (i == AppTabs.home) HomeStatsCard.refreshCounts();
      });
    }
  }

  @override
  void dispose() {
    _tabWorker?.dispose();
    super.dispose();
  }

  static Widget _split(Widget child) => DecoratedBox(
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: ProfileLook.divider))),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final auth = _auth;
    if (auth == null) return const SizedBox.shrink();
    return Obx(() {
      final jobs = auth.jobsBrowseEnabled;
      final requests = SocialMeController.maybe?.me.value?.counts.friendRequests ?? 0;
      final offers = MyEnquiryCountController.maybe?.offers.value ?? 0;
      return Container(
        key: HomeStatsCard.cardKey,
        margin: DS.gapInsets(l: 20, t: 4, r: 20),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: ProfileLook.statsShadow),
        child: Row(
          children: [
            Expanded(
              child: _StatsPart(
                key: HomeStatsCard.requestsKey,
                art: ListingArt.friendRequest,
                label: ExploreStrings.statsRequests,
                count: requests,
                plus: true,
                onTap: () => OutingNav.openFriendRequests<void>(),
              ),
            ),
            Expanded(
              child: _split(_StatsPart(
                key: HomeStatsCard.enquiriesKey,
                art: ListingArt.clipboard,
                label: ExploreStrings.statsEnquiries,
                count: offers,
                onTap: () => Get.toNamed<void>(AppRoutes.myEnquiries),
              )),
            ),
            if (jobs)
              Expanded(
                child: _split(_StatsPart(
                  key: HomeStatsCard.jobsKey,
                  art: ListingArt.briefcase,
                  label: ExploreStrings.statsJobs,
                  onTap: () => Get.toNamed<void>(AppRoutes.jobs),
                )),
              ),
          ],
        ),
      );
    });
  }
}

class _StatsPart extends StatelessWidget {
  const _StatsPart({super.key, required this.art, required this.label, required this.onTap, this.count, this.plus = false});

  final String art;
  final String label;
  final int? count;
  final bool plus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = count ?? 0;
    final icon = DS.s(HomeStatsCard.iconSize, scaled: false);
    final unit = icon / HomeStatsCard.iconSize;
    return Semantics(
      button: true,
      label: n > 0 ? '$label, $n new' : label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Padding(
          padding: DS.sym(h: 4, v: 12),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: icon,
                  height: icon,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(child: Image.asset(art, fit: BoxFit.contain, filterQuality: FilterQuality.high)),
                      if (plus)
                        Positioned(
                          right: -2 * unit,
                          bottom: 0,
                          child: Container(
                            key: HomeStatsCard.requestsPlusKey,
                            width: 12 * unit,
                            height: 12 * unit,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: DesignColors.brandNavy, shape: BoxShape.circle, border: Border.all(color: DesignColors.surface, width: unit)),
                            child: Icon(Icons.add, size: DS.s(9, scaled: false), color: DesignColors.onPrimary),
                          ),
                        ),
                      if (n > 0)
                        Positioned(
                          top: -DS.s(6, scaled: false),
                          left: n > 99 ? icon - DS.s(7, scaled: false) : null,
                          right: n > 99 ? null : -DS.s(10, scaled: false),
                          child: RoundIconButton3D.count(n > 99 ? '99+' : '$n', scaled: false),
                        ),
                    ],
                  ),
                ),
                Gap.v(6),
                FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: Ink3D.text(12, FontWeight.w400, Ink3D.sub, letterSpacing: 0))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
