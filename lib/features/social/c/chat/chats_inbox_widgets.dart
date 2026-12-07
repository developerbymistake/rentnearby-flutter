import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../outings/outing_look.dart';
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
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: SingleChildScrollView(
          key: const ValueKey('chat_filter_chips'),
          scrollDirection: Axis.horizontal,
          padding: DS.gapInsets(l: 14, t: 4, r: 14, b: 12),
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
        ),
      );
}

class ChatFilterChip extends StatelessWidget {
  const ChatFilterChip({super.key, required this.label, required this.on, required this.count, required this.onTap});

  final String label;
  final bool on;
  final int count;
  final VoidCallback onTap;

  static const Color offFill = DesignColors.surface;
  static final ListingTone onTone = ListingTone.indigo;

  @override
  Widget build(BuildContext context) {
    return Tap3D(
      onTap: onTap,
      selected: on,
      label: count > 0 ? '$label, $count' : label,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(ControlSizes.chip)),
        padding: DS.sym(h: 16),
        decoration: BoxDecoration(
          color: on ? null : offFill,
          gradient: on ? onTone.gradient : null,
          borderRadius: DS.circular(20),
          boxShadow: BuddyLook.cardShadows(DS.size),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, maxLines: 1, softWrap: false, style: Ink3D.text(13, FontWeight.w700, on ? DesignColors.onPrimary : BuddyLook.subText, letterSpacing: 0)),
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

/// A tappable line above the rows for unread that lives in another list (Requests).
class ChatUnreadBanner extends StatelessWidget {
  const ChatUnreadBanner({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        key: const ValueKey('chat_unread_banner'),
        padding: EdgeInsets.fromLTRB(DS.s(14), DS.gv(4), DS.s(14), DS.gv(8)),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Tap3D(
            onTap: onTap,
            label: label,
            exclude: true,
            child: Container(
              constraints: BoxConstraints(minHeight: DS.s(ControlSizes.chip)),
              padding: DS.sym(h: 16),
              decoration: BoxDecoration(
                color: ChatFilterChip.offFill,
                borderRadius: DS.circular(20),
                boxShadow: BuddyLook.cardShadows(DS.size),
              ),
              alignment: Alignment.center,
              child: Text(label, maxLines: 1, softWrap: false, style: Ink3D.text(13, FontWeight.w700, BuddyLook.subText, letterSpacing: 0)),
            ),
          ),
        ),
      );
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
  const ChatRequestsButton({super.key, required this.count, required this.onTap, required this.size});

  final int count;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final label = count > 0 ? '${ChatsStrings.requestsTitle}, $count' : ChatsStrings.requestsTitle;
    final unit = size / 46;
    return Tooltip(
      key: const ValueKey('chat_requests_button'),
      message: label,
      excludeFromSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          RoundIconButton3D(
            asset: ListingArt.chatRequest,
            onTap: onTap,
            semanticsLabel: label,
            size: size,
            scaled: false,
            badge: count > 0 ? IgnorePointer(child: ExcludeSemantics(child: _PinkCount(key: const ValueKey('chat_requests_count'), count: count, border: DesignColors.surface))) : null,
          ),
          Positioned(
            right: 8 * unit,
            bottom: 9 * unit,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey('chat_requests_plus'),
                width: 13 * unit,
                height: 13 * unit,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: DesignColors.brandNavy, shape: BoxShape.circle, border: Border.all(color: DesignColors.surface, width: unit)),
                child: Icon(Icons.add, size: DS.s(10, scaled: false), color: DesignColors.onPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// New chat: the extended blue button with the speech balloon art at the bottom right.
class NewChatFab extends StatelessWidget {
  const NewChatFab({super.key, required this.onTap});

  final VoidCallback onTap;

  static const Key fabKey = ValueKey('chat_new_chat_fab');

  /// Design height (64 on screen at the approved scale); the list pads its end by it.
  static const double height = 71;

  @override
  Widget build(BuildContext context) => Semantics(
        key: fabKey,
        button: true,
        label: ChatsStrings.newChat,
        excludeSemantics: true,
        onTap: onTap,
        child: Tap3D(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: DS.s(height), maxWidth: MediaQuery.sizeOf(context).width - DS.s(44)),
            padding: DS.insets(l: 18, t: 6, r: 27, b: 6),
            decoration: BoxDecoration(gradient: ListingTone.indigo.gradient, borderRadius: DS.circular(36), boxShadow: OutingLook.fabGlow(ListingTone.indigo)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(ListingArt.speechBalloon, width: DS.s(47), height: DS.s(47)),
                Gap.h(12),
                Flexible(
                  child: Text(ChatsStrings.newChat, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                ),
              ],
            ),
          ),
        ),
      );
}
