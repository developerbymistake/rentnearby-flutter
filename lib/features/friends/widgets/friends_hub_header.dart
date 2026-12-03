import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../controllers/auth_controller.dart';
import '../../../design/design.dart';
import '../../buddy/buddy_strings.dart';
import '../../buddy/widgets/username_qr_sheet.dart';
import '../../social/shared/social_me_controller.dart';
import '../find/scan_to_add.dart';
import '../friends_strings.dart';

/// Plain header of the Friends page: back, title and subtitle, then Search (find by username) and My QR.
class FriendsHubHeader extends StatelessWidget {
  const FriendsHubHeader({super.key, required this.onBack});

  final VoidCallback onBack;

  static const Key searchKey = ValueKey('friends_header_search');
  static const Key qrKey = ValueKey('friends_header_qr');

  static Widget _line(String text, TextStyle style) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, softWrap: false, style: style),
      );

  Widget _qrButton(BuildContext context, String? username, String? name) {
    final has = username != null && username.isNotEmpty;
    final button = ChatRoundButton3D(
      key: qrKey,
      icon: Icons.qr_code_2_rounded,
      tooltip: BuddyStrings.showQr,
      tone: ListingTone.indigo,
      size: HeaderButton3D.size,
      scaled: false,
      onTap: has ? () => UsernameQrSheet.show(context, username: username, name: name ?? '') : null,
    );
    return has ? button : Opacity(opacity: Alpha.v45, child: button);
  }

  Widget _qr(BuildContext context) {
    final me = SocialMeController.maybe;
    final user = Get.isRegistered<AuthController>() ? Get.find<AuthController>().user : null;
    if (me == null && user == null) return _qrButton(context, null, null);
    return Obx(() {
      final profile = me?.me.value?.profile;
      return _qrButton(context, profile?.username ?? user?.value?.username, profile?.name ?? user?.value?.name);
    });
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(18), 0),
        child: Row(
          children: [
            ChatRoundButton3D(icon: Icons.chevron_left_rounded, onTap: onBack, tooltip: 'Back', tone: ListingTone.indigo, size: HeaderButton3D.size, scaled: false),
            Gap.h(12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: _line(FriendsStrings.friends, Ink3D.text(narrow ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2))),
                  _line(FriendsStrings.travelConnections, Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.35)),
                ],
              ),
            ),
            Gap.h(8),
            RoundIconButton3D(
              key: searchKey,
              asset: ListingArt.search,
              size: HeaderButton3D.size,
              scaled: false,
              semanticsLabel: FriendsStrings.findByUsername,
              onTap: () => const ScanToAdd().findByUsername(context),
            ),
            Gap.h(10),
            _qr(context),
          ],
        ),
      ),
    );
  }
}
