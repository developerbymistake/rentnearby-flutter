import 'package:flutter/material.dart';

import '../../shared/widgets/buddy_avatar.dart';
import '../notice_copy.dart';
import 'inbox_flat_row.dart';

class SocialNoticeCard extends StatelessWidget {
  const SocialNoticeCard({super.key, required this.view, required this.time, required this.isRead, this.onTap});

  final NoticeView view;
  final String time;
  final bool isRead;
  final VoidCallback? onTap;

  static const Key dotKey = InboxFlatRow.dotKey;

  @override
  Widget build(BuildContext context) {
    final name = view.actorName;
    final initial = (name ?? '').trim().isEmpty ? '' : name!.trim().substring(0, 1).toUpperCase();
    return InboxFlatRow(
      leading: InboxFlatRow.face(BuddyAvatar(initial: initial, seed: view.actorSeed, photoUrl: view.actorPhotoUrl)),
      line: InboxFlatRow.spans(view.title, name: name, place: view.place),
      body: view.body,
      time: time,
      isRead: isRead,
      semanticLabel: view.body.isEmpty ? view.title : '${view.title}. ${view.body}',
      onTap: onTap,
    );
  }
}
