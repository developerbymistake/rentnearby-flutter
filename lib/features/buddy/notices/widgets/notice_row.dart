import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../shared/buddy_format.dart';
import '../../shared/buddy_look.dart';
import '../models/notice_models.dart';
import '../../../owner_core/session/owner_notice_registry.dart';
import '../notice_copy.dart';
import 'inbox_flat_row.dart';
import 'social_notice_row.dart';

class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.notice, required this.onTap, this.now});

  final Notice notice;
  final VoidCallback onTap;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final view = OwnerNoticeRegistry.viewOf(notice);
    if (view == null) return const SizedBox.shrink();
    final time = BuddyFormat.ago(notice.updatedAt ?? notice.createdAt, now: now);
    if (view.social) return SocialNoticeCard(view: view, time: time, isRead: notice.isRead, onTap: onTap);
    return NoticeCard(view: view, time: time, isRead: notice.isRead, onTap: onTap);
  }
}

class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.view, required this.time, required this.isRead, this.onTap});

  final NoticeView view;
  final String time;
  final bool isRead;
  final VoidCallback? onTap;

  static ListingTone toneOf(NoticeTone t) => switch (t) {
        NoticeTone.teal => BuddyLook.teal,
        NoticeTone.indigo => BuddyLook.indigo,
        NoticeTone.rose => BuddyLook.rose,
      };

  @override
  Widget build(BuildContext context) {
    final tone = toneOf(view.tone);
    return InboxFlatRow(
      leading: InboxGlyph(icon: InboxGlyphs.of(view.tag), tone: tone),
      line: [TextSpan(text: view.title, style: InboxFlatRow.strong)],
      body: view.body,
      time: time,
      tag: view.tag,
      tagTone: tone,
      isRead: isRead,
      semanticLabel: view.body.isEmpty ? view.title : '${view.title}. ${view.body}',
      onTap: onTap,
    );
  }
}
