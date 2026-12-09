import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../../../design/design.dart';
import '../../outings/outing_look.dart';
import '../../social/a/profile/profile_look.dart';
import '../../social/shared/social_nav.dart';
import '../controllers/friend_actions.dart';
import '../friend_state_store.dart';
import '../friends_strings.dart';
import '../models/friend_models.dart';

/// The ONE friend button (P4a-P4d): Add friend, Request pending, Accept, Message. Every button of a person reads the same
/// [FriendStateStore] entry, so they all flip together; [state] (the server answer) shows until the store holds one.
class FriendButton extends StatefulWidget {
  const FriendButton({
    super.key,
    required this.userId,
    required this.state,
    this.compact = false,
    this.round = false,
    this.name = '',
    this.photoUrl,
    this.source = FriendRequestSource.profile,
  });

  final String userId;
  final FriendState state;
  final bool compact;

  /// Icon-only 58 dp button (the profile after a little scroll); the label is only spoken.
  final bool round;
  final String name;
  final String? photoUrl;
  final FriendRequestSource source;

  static const Key addKey = ValueKey('friend_button_add');
  static const Key pendingKey = ValueKey('friend_button_pending');
  static const Key acceptKey = ValueKey('friend_button_accept');
  static const Key messageKey = ValueKey('friend_button_message');

  static String labelOf(FriendStateKind k) => switch (k) {
        FriendStateKind.requested => FriendsStrings.requestPending,
        FriendStateKind.received => FriendsStrings.accept,
        FriendStateKind.friends => FriendsStrings.message,
        _ => FriendsStrings.addFriend,
      };

  @override
  State<FriendButton> createState() => _FriendButtonState();
}

class _FriendButtonState extends State<FriendButton> {
  final String _clientRequestId = const Uuid().v4();
  Timer? _cooldown;

  FriendStateStore get _store => FriendStateStore.to;

  String get _first {
    final n = widget.name.trim();
    final i = n.indexOf(' ');
    return i < 0 ? n : n.substring(0, i);
  }

  @override
  void dispose() {
    _cooldown?.cancel();
    super.dispose();
  }

  void _armCooldown(FriendState s) {
    final at = s.availableAt;
    _cooldown?.cancel();
    if (s.state != FriendStateKind.cooldown || at == null) return;
    final left = at.toUtc().difference(DateTime.now().toUtc());
    if (left.isNegative) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _store.set(widget.userId, FriendState.none));
      return;
    }
    _cooldown = Timer(left, () => _store.set(widget.userId, FriendState.none));
  }

  Future<void> _tap(FriendState s) async {
    switch (s.state) {
      case FriendStateKind.none:
        await FriendActions.send(context, userId: widget.userId, firstName: _first, clientRequestId: _clientRequestId, source: widget.source, current: s);
      case FriendStateKind.received:
        final id = s.requestId;
        if (id != null) await FriendActions.accept(userId: widget.userId, requestId: id, firstName: _first, current: s);
      case FriendStateKind.friends:
        SocialNav.openDirectChat(userId: widget.userId, name: widget.name, photoUrl: widget.photoUrl);
      case FriendStateKind.requested || FriendStateKind.cooldown || FriendStateKind.self:
        break;
    }
  }

  Widget _pill(FriendState s, bool busy) {
    final tone = ProfileLook.tone;
    final label = FriendButton.labelOf(s.state);
    final height = widget.compact ? ControlSizes.smallPill : ProfileLook.fab;
    final font = widget.compact ? 13.0 : 16.0;
    final key = switch (s.state) {
      FriendStateKind.requested => FriendButton.pendingKey,
      FriendStateKind.received => FriendButton.acceptKey,
      FriendStateKind.friends => FriendButton.messageKey,
      _ => FriendButton.addKey,
    };
    final off = s.state == FriendStateKind.requested || s.state == FriendStateKind.cooldown;
    final icon = switch (s.state) {
      FriendStateKind.requested || FriendStateKind.cooldown => Icons.hourglass_top_rounded,
      FriendStateKind.friends => Icons.chat_bubble_rounded,
      FriendStateKind.received => Icons.check_rounded,
      _ => Icons.person_add_alt_1_rounded,
    };
    if (widget.round) {
      final size = DS.s(OutingLook.fabRound);
      return Tap3D(
        tapKey: key,
        label: label,
        exclude: true,
        onTap: off || busy ? null : () => _tap(s),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: off ? null : tone.gradient,
            color: off ? ProfileLook.pendingFill : null,
            boxShadow: off ? null : ProfileLook.fabGlow(tone),
          ),
          child: busy && !off
              ? SizedBox(
                  width: DS.s(22),
                  height: DS.s(22),
                  child: const CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : Icon(
                  icon,
                  size: DS.s(24),
                  color: off ? ProfileLook.pendingInk : Colors.white,
                ),
        ),
      );
    }
    if (widget.compact && s.state == FriendStateKind.friends) {
      return WhitePillButton(key: key, tone: tone, label: label, onTap: () => _tap(s), height: height, fontSize: font, expand: false);
    }
    return GradientPillButton(
      key: key,
      tone: tone,
      label: label,
      icon: widget.compact ? null : icon,
      height: height,
      fontSize: font,
      expand: false,
      enabled: !off,
      offColor: ProfileLook.pendingFill,
      offLabelColor: ProfileLook.pendingInk,
      shadows: off || widget.compact ? null : ProfileLook.fabGlow(tone),
      loading: busy && !off,
      onTap: () => _tap(s),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final s = _store.of(widget.userId, widget.state);
      if (s.state == FriendStateKind.self) return const SizedBox.shrink();
      _armCooldown(s);
      final busy = _store.isBusy(widget.userId);
      return IgnorePointer(ignoring: busy, child: _pill(s, busy));
    });
  }
}
