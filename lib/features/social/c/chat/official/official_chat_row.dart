import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../../config/app_routes.dart';
import '../../../../../design/design.dart';
import '../../../../../widgets/verified_tick.dart';
import '../social_room_rows.dart';
import 'official_chat_models.dart';
import 'official_chat_strings.dart';
import 'official_chat_widgets.dart';

/// The pinned Bakhli row of the Chats list.
class OfficialChatRow extends StatelessWidget {
  const OfficialChatRow({
    super.key,
    required this.latest,
    required this.unread,
  });

  final OfficialMessage? latest;
  final int unread;

  static const Key rowKey = ValueKey('official_row');

  @override
  Widget build(BuildContext context) => SocialChatCard(
    key: rowKey,
    leading: const OfficialLogo(),
    title: OfficialChatStrings.name,
    titleTrailing: const VerifiedTick(
      color: DesignColors.brandRoyal,
      semanticLabel: OfficialChatStrings.verifiedLabel,
    ),
    preview: latest?.firstLine ?? OfficialChatStrings.subtitle,
    at: latest?.createdAt,
    unread: unread,
    onTap: () => Get.toNamed(AppRoutes.officialChat),
  );
}
