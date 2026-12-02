import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../../design/extra/ext_chat.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../outings/page/sections/outing_fab.dart';
import 'chats_strings.dart';

enum ChatFilter { all, friends, groups, unread }

class ChatFilterChips extends StatelessWidget {
  const ChatFilterChips({super.key, required this.selected, required this.unread, required this.onTap});

  final ChatFilter selected;
  final int unread;
  final ValueChanged<ChatFilter> onTap;

  static String _label(ChatFilter f) => switch (f) {
        ChatFilter.all => ChatsStrings.all,
        ChatFilter.friends => ChatsStrings.friends,
        ChatFilter.unread => ChatsStrings.unread,
        ChatFilter.groups => ChatsStrings.groups,
      };

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        key: const ValueKey('chat_filter_chips'),
        scrollDirection: Axis.horizontal,
        padding: DS.gapInsets(l: 18, t: 4, r: 18, b: 10),
        child: Row(
          children: [
            for (final f in ChatFilter.values) ...[
              if (f != ChatFilter.all) Gap.h(8),
              ChatFilterChip(
                key: ValueKey('chat_filter_${f.name}'),
                label: _label(f),
                on: f == selected,
                count: f == ChatFilter.unread ? unread : 0,
                onTap: () => onTap(f),
              ),
            ],
          ],
        ),
      );
}

class ChatFilterChip extends StatelessWidget {
  const ChatFilterChip({super.key, required this.label, required this.on, required this.count, required this.onTap});

  final String label;
  final bool on;
  final int count;
  final VoidCallback onTap;

  static const Color offFill = DesignColors.chipBackground;
  static const Color onFill = BuddyLook.checkOff;

  @override
  Widget build(BuildContext context) {
    return Tap3D(
      onTap: onTap,
      selected: on,
      label: count > 0 ? '$label, $count' : label,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(40)),
        padding: DS.sym(h: 16),
        decoration: BoxDecoration(color: on ? onFill : offFill, borderRadius: DS.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, maxLines: 1, softWrap: false, style: Ink3D.text(13, FontWeight.w700, on ? Ink3D.title : BuddyLook.subText, letterSpacing: 0)),
            if (count > 0) ...[
              Gap.h(6),
              _PinkCount(count: count),
            ],
          ],
        ),
      ),
    );
  }
}

class _PinkCount extends StatelessWidget {
  const _PinkCount({super.key, required this.count, this.border});

  final int count;
  final Color? border;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minWidth: DS.s(20), minHeight: DS.s(20)),
        padding: DS.sym(h: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: BuddyLook.countBadge,
          borderRadius: DS.circular(10),
          border: border == null ? null : Border.all(color: border!, width: DS.s(2)),
        ),
        child: Text(count > 99 ? '99+' : '$count', maxLines: 1, textScaler: TextScaler.noScaling, style: Ink3D.text(11, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
      );
}

class ChatRequestsButton extends StatelessWidget {
  const ChatRequestsButton({super.key, required this.count, required this.onTap, required this.tone, required this.size, required this.page});

  final int count;
  final VoidCallback onTap;
  final ListingTone tone;
  final double size;
  final Color page;

  @override
  Widget build(BuildContext context) {
    final label = count > 0 ? '${ChatsStrings.requestsTitle}, $count' : ChatsStrings.requestsTitle;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ChatRoundButton3D(key: const ValueKey('chat_requests_button'), icon: Icons.mail_rounded, onTap: onTap, tooltip: label, tone: tone, gradient: true, size: size),
        if (count > 0)
          Positioned(
            top: -DS.s(4),
            right: -DS.s(4),
            child: IgnorePointer(child: ExcludeSemantics(child: _PinkCount(key: const ValueKey('chat_requests_count'), count: count, border: page))),
          ),
      ],
    );
  }
}

final ValueListenable<bool> _alwaysRound = ValueNotifier<bool>(true);

/// New chat (frame CH1, WhatsApp style): the round OutingFab at the bottom right, never a pill.
class NewChatFab extends StatelessWidget {
  const NewChatFab({super.key, required this.onTap});

  final VoidCallback onTap;

  static const Key fabKey = ValueKey('chat_new_chat_fab');

  @override
  Widget build(BuildContext context) => KeyedSubtree(
        key: fabKey,
        child: OutingFab(collapsed: _alwaysRound, label: ChatsStrings.newChat, icon: Icons.chat_rounded, tone: ListingTone.indigo, onTap: onTap),
      );
}
