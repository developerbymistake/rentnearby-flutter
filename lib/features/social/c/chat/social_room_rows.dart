import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../../design/extra/ext_chat.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_avatar.dart';
import '../../shared/social_nav.dart';
import '../../../outings/models/outing_models.dart';
import '../../../trip/widgets/hub/hub_art.dart';
import '../../../outings/outing_look.dart';
import '../../../outings/outing_strings.dart';
import '../../../buddy/notices/widgets/inbox_flat_row.dart';
import '../../shared/widgets/social_avatar_stack.dart';
import 'chat_strings_outing.dart';
import 'chats_strings.dart';
import 'models/chat_models.dart';

abstract final class SocialChatTime {
  static String ago(DateTime? at, {DateTime? now}) {
    if (at == null) return '';
    final diff = (now ?? DateTime.now()).toUtc().difference(at.toUtc());
    if (diff.inMinutes < 1) return 'now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    final l = at.toLocal();
    return '${l.day}/${l.month}';
  }

  static String badge(int n) => n <= 0 ? '' : (n > 99 ? '99+' : '$n');
}

/// Frame CH1: one flat white chat card (avatar or kind tile, bold name with a grey inline line, preview, time and count).
class SocialChatCard extends StatelessWidget {
  const SocialChatCard({
    super.key,
    required this.leading,
    required this.title,
    this.inline,
    this.tag,
    this.tagColor,
    this.meta,
    required this.preview,
    required this.at,
    required this.unread,
    required this.onTap,
    this.dimmed = false,
    this.titleTrailing,
  });

  final Widget leading;
  final String title;
  final String? inline;
  final String? tag;
  final Color? tagColor;
  final String? meta;
  final String preview;
  final DateTime? at;
  final int unread;
  final VoidCallback onTap;
  final bool dimmed;
  final Widget? titleTrailing;

  Widget _title() {
    final style = Ink3D.text(
      15.5,
      FontWeight.w600,
      Ink3D.title,
      letterSpacing: 0,
    );
    final trailing = titleTrailing;
    if (trailing == null)
      return Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    return Text.rich(
      TextSpan(
        text: title,
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: EdgeInsets.only(left: DS.s(5)),
              child: trailing,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }

  Widget _tagText() => Text(tag!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(10, FontWeight.w700, tagColor ?? BuddyLook.greyText, letterSpacing: 0.4));

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: DS.all(14),
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(InboxFlatRow.radius), boxShadow: BuddyLook.cardShadows(DS.size)),
      child: Row(
        children: [
          InboxFlatRow.face(leading),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(child: _title()),
                    if ((inline ?? '').isNotEmpty) ...[
                      Gap.h(5),
                      Flexible(child: Text('· $inline', maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0))),
                    ],
                    if ((tag ?? '').isNotEmpty && !dimmed) ...[
                      Gap.h(6),
                      Flexible(child: _tagText()),
                    ],
                  ],
                ),
                // A closed chat's tag carries the reason, so it gets its own line and is never cut by a long name.
                if ((tag ?? '').isNotEmpty && dimmed) _tagText(),
                if ((meta ?? '').isNotEmpty) ...[
                  Gap.v(3),
                  Text(meta!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0)),
                ],
                Gap.v(3),
                Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w400, Ink3D.body, letterSpacing: 0)),
              ],
            ),
          ),
          Gap.h(8),
          _TimeAndCount(at: at, unread: unread),
        ],
      ),
    );
    return Padding(
      padding: DS.gapInsets(l: 14, r: 14, b: 12),
      child: Tap3D(
        onTap: onTap,
        label: [title, ?inline, ?tag, ?meta, preview, SocialChatTime.ago(at), if (unread > 0) '$unread unread'].join(', '),
        exclude: true,
        child: dimmed ? Opacity(opacity: Alpha.half, child: card) : card,
      ),
    );
  }

  static Widget kindTile(ListingTone tone, String art) => Container(
        width: DS.s(BuddyAvatarSize.md.box),
        height: DS.s(BuddyAvatarSize.md.box),
        alignment: Alignment.center,
        decoration: BoxDecoration(gradient: tone.gradient, borderRadius: DS.circular(14)),
        child: Image.asset(art, width: DS.s(30), height: DS.s(30)),
      );
}

/// Loading bone of the CH1 card (frame CH1e): round bone, two text bones and a time bone.
class SocialChatCardSkeleton extends StatelessWidget {
  const SocialChatCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: 14, r: 14, b: 12),
        child: Container(
          padding: DS.all(14),
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(InboxFlatRow.radius), boxShadow: BuddyLook.cardShadows(DS.size)),
          child: Row(
            children: [
              SkeletonBox(width: DS.s(InboxFlatRow.faceSize), height: DS.s(InboxFlatRow.faceSize), borderRadius: DS.circular(InboxFlatRow.faceSize / 2)),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(widthFactor: 0.5, child: SkeletonBox(height: DS.s(12), borderRadius: DS.circular(8))),
                    Gap.v(8),
                    FractionallySizedBox(widthFactor: 0.85, child: SkeletonBox(height: DS.s(12), borderRadius: DS.circular(8))),
                  ],
                ),
              ),
              Gap.h(8),
              SkeletonBox(width: DS.s(28), height: DS.s(12), borderRadius: DS.circular(8)),
            ],
          ),
        ),
      );
}

class SocialPersonRoomRow extends StatelessWidget {
  const SocialPersonRoomRow({super.key, required this.room, required this.index});

  final ChatRoomModel room;
  final int index;

  static String subtitleOf(ChatRoomModel r) {
    final s = r.subtitle;
    if (s != null && s.isNotEmpty) return s;
    if (r.peerIsFriend) return OutingStrings.friendsTitle;
    return r.peer?.homeCity ?? ChatStrings.newToYou;
  }

  @override
  Widget build(BuildContext context) {
    final peer = room.peer;
    final name = peer?.name ?? '';
    return SocialChatCard(
      key: ValueKey('social_room_${room.roomId}'),
      leading: BuddyAvatar(initial: peer?.initial.isNotEmpty == true ? peer!.initial : ChatLook3D.initialOf(name), seed: peer?.userId ?? room.roomId, photoUrl: peer?.photoUrl),
      title: peer?.shortName ?? '',
      inline: subtitleOf(room),
      preview: room.preview ?? ChatStrings.sayHi,
      at: room.lastMessageAt,
      unread: room.unread,
      onTap: () => SocialNav.openRoom(room.roomId),
    );
  }
}

class SocialTripRoomRow extends StatelessWidget {
  const SocialTripRoomRow({super.key, required this.room, required this.index, this.showTag = false});

  final ChatRoomModel room;
  final int index;
  final bool showTag;

  /// The Trips-tab tile of the group: Plans art for a plan chat, Events art for an event chat, the bike for a ride.
  static (String, ListingTone) lookOf(RoomTrip? trip) {
    final kind = trip?.outingKind ?? OutingKind.plan;
    final art = switch (kind) {
      OutingKind.plan => HubArt.travelingCouple,
      OutingKind.event => ListingArt.ferrisWheel,
      OutingKind.ride => HubArt.motorcycle,
    };
    return (art, OutingLook.tone(kind));
  }

  @override
  Widget build(BuildContext context) {
    final trip = room.trip;
    final (art, tone) = lookOf(trip);
    final stackHasFaces = (trip?.photoUrls.isNotEmpty ?? false) || (trip?.initials.isNotEmpty ?? false);
    return Padding(
      padding: DS.gapInsets(l: 14, r: 14, b: 12),
      child: Tap3D(
        key: ValueKey('social_trip_room_${room.roomId}'),
        onTap: () => SocialNav.openRoom(room.roomId),
        label: [trip?.title ?? '', ChatStrings.members(trip?.memberCount ?? 0), room.preview ?? ''].join(', '),
        exclude: true,
        child: Container(
          padding: DS.all(14),
          decoration: BoxDecoration(
            color: DesignColors.surface,
            borderRadius: DS.circular(InboxFlatRow.radius),
            boxShadow: BuddyLook.cardShadows(DS.size),
          ),
          child: Row(
            children: [
              Container(
                width: DS.s(InboxFlatRow.faceSize),
                height: DS.s(InboxFlatRow.faceSize),
                alignment: Alignment.center,
                decoration: BoxDecoration(gradient: tone.gradient, borderRadius: DS.circular(18)),
                child: Image.asset(art, width: DS.s(40), height: DS.s(40)),
              ),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(child: Text(trip?.title ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0))),
                      if (showTag) ...[
                        Gap.h(6),
                        Text(ChatsStrings.groupTag, key: const ValueKey('social_trip_room_tag'), maxLines: 1, style: Ink3D.text(10, FontWeight.w700, tone.g2, letterSpacing: 0.4)),
                      ],
                    ]),
                    Gap.v(3),
                    Row(children: [
                      if (stackHasFaces) ...[
                        SocialAvatarStack(photoUrls: trip?.photoUrls ?? const [], initials: trip?.initials ?? const []),
                        Gap.h(6),
                      ],
                      Flexible(child: Text(ChatStrings.members(trip?.memberCount ?? 0), maxLines: 1, style: Ink3D.text(12.5, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0))),
                    ]),
                    if ((room.preview ?? '').isNotEmpty) ...[
                      Gap.v(4),
                      Text(room.preview!, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.body, letterSpacing: 0)),
                    ],
                  ],
                ),
              ),
              Gap.h(8),
              _TimeAndCount(at: room.lastMessageAt, unread: room.unread),
            ],
          ),
        ),
      ),
    );
  }
}

class SocialRequestRow extends StatelessWidget {
  const SocialRequestRow({super.key, required this.room});

  final ChatRoomModel room;

  @override
  Widget build(BuildContext context) {
    final peer = room.peer;
    final name = peer?.name ?? '';
    final preview = room.preview ?? '';
    return Padding(
      padding: DS.gapInsets(l: 14, r: 14, b: 12),
      child: Tap3D(
        key: ValueKey('social_request_${room.roomId}'),
        onTap: () => SocialNav.openRoom(room.roomId),
        label: [peer?.shortName ?? '', preview, SocialChatTime.ago(room.lastMessageAt), if (room.unread > 0) '${room.unread} unread'].join(', '),
        exclude: true,
        child: Container(
          padding: DS.all(14),
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(InboxFlatRow.radius), boxShadow: BuddyLook.cardShadows(DS.size)),
          child: Row(
            children: [
              InboxFlatRow.face(BuddyAvatar(initial: peer?.initial ?? ChatLook3D.initialOf(name), seed: peer?.userId ?? room.roomId, photoUrl: peer?.photoUrl)),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(peer?.shortName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15.5, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                    Gap.v(4),
                    Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w400, Ink3D.body, letterSpacing: 0)),
                  ],
                ),
              ),
              Gap.h(8),
              _TimeAndCount(at: room.lastMessageAt, unread: room.unread),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeAndCount extends StatelessWidget {
  const _TimeAndCount({required this.at, required this.unread});

  final DateTime? at;
  final int unread;

  @override
  Widget build(BuildContext context) {
    final badge = SocialChatTime.badge(unread);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(SocialChatTime.ago(at), style: Ink3D.text(12, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0)),
        if (badge.isNotEmpty) ...[
          Gap.v(8),
          Container(
            constraints: BoxConstraints(minWidth: DS.s(26), minHeight: DS.s(26)),
            padding: DS.sym(h: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: BuddyLook.countBadge, borderRadius: DS.circular(13)),
            child: Text(badge, textScaler: TextScaler.noScaling, style: Ink3D.text(12.5, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
          ),
        ],
      ],
    );
  }
}
