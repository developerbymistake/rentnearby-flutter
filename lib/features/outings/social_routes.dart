import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../../navigation/traveller_gate.dart';
import 'invite/invite_friends_screen.dart';
import 'invite/invite_link_sheet.dart';
import 'invite/invite_preview_screen.dart';
import 'models/outing_models.dart';
import 'outing_nav.dart';
import 'outing_route_names.dart';
import 'requests/banned_members_screen.dart';

/// GetPages of the requests, invites and members screens (APP-7 adds [pages] to `AppRoutes.routes`); all traveller-only.
abstract final class SocialRoutes {
  /// Frame C3 (owner only). Not in `OutingRouteNames` yet (request line to APP-0); APP-7 adds it to `travellerOnly`.
  static const String banned = '/outing-banned';

  static Future<T?>? openBanned<T>(String tripId, OutingKind kind) =>
      Get.toNamed<T>(banned, arguments: {OutingRouteArgs.tripId: tripId, OutingRouteArgs.kind: kind.wire});

  static final List<GetPage<dynamic>> pages = [
    GetPage<dynamic>(name: OutingRouteNames.inviteFriends, page: InviteFriendsScreen.fromRoute, transition: Transition.rightToLeft, middlewares: [TravellerOnlyMiddleware()]),
    GetPage<dynamic>(name: OutingRouteNames.invitePreview, page: InvitePreviewScreen.fromRoute, transition: Transition.rightToLeft, middlewares: [TravellerOnlyMiddleware()]),
    GetPage<dynamic>(name: banned, page: BannedMembersScreen.fromRoute, transition: Transition.rightToLeft, middlewares: [TravellerOnlyMiddleware()]),
    GetPage<dynamic>(
      name: OutingRouteNames.inviteLink,
      page: InviteLinkRoutePage.fromRoute,
      opaque: false,
      transition: Transition.fade,
      middlewares: [TravellerOnlyMiddleware()],
    ),
  ];
}

/// `OutingNav.openInviteLink` as a route: the V2 sheet over a scrim (a tap on the scrim closes it).
class InviteLinkRoutePage extends StatelessWidget {
  const InviteLinkRoutePage({super.key, required this.tripId, this.kind = OutingKind.plan});

  final String tripId;
  final OutingKind kind;

  static Widget fromRoute() {
    final a = OutingNav.args();
    return InviteLinkRoutePage(tripId: OutingNav.tripIdOf(a) ?? '', kind: OutingKind.parse(a[OutingRouteArgs.kind]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DesignColors.scrim,
        body: Stack(
          children: [
            Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => Navigator.of(context).maybePop())),
            Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560), child: InviteLinkSheet(tripId: tripId, kind: kind)),
            ),
          ],
        ),
      );
}
