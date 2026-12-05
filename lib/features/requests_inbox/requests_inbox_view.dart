import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../config/error_messages.dart';
import '../../config/notification_inbox_strings.dart';
import '../../design/design.dart';
import '../../utils/app_toast.dart';
import '../../widgets/empty_section_line.dart';
import '../buddy/notices/notice_strings.dart';
import '../buddy/notices/widgets/inbox_flat_row.dart';
import '../buddy/shared/widgets/buddy_avatar.dart';
import '../outings/data/outing_errors.dart';
import '../outings/models/outing_inbox_models.dart';
import '../outings/models/outing_models.dart';
import '../outings/outing_nav.dart';
import '../outings/outing_strings.dart';
import '../outings/requests/outing_limit_prompt.dart';
import '../outings/requests/person_row.dart';
import '../outings/requests/requests_strings.dart';
import '../social/shared/social_nav.dart';
import 'requests_inbox_controller.dart';

/// Body of the Notifications > Requests tab (frames N1b, N1c). The tab itself lives in `notifications_screen.dart`.
class RequestsInboxView extends StatefulWidget {
  const RequestsInboxView({super.key, required this.controller, this.bottomPadding = 0});

  final RequestsInboxController controller;
  final double bottomPadding;

  static const Key emptyKey = ValueKey('requests_inbox_empty');
  static Key rowKey(String id) => ValueKey('requests_inbox_row_$id');
  static Key acceptKey(String id) => ValueKey('requests_inbox_accept_$id');
  static Key declineKey(String id) => ValueKey('requests_inbox_decline_$id');

  /// The grey line under the name: "Friend request" / "Wants to join Nainital trip" / "Invited you to Sunset walk".
  static String lineOf(RequestInboxRow r) {
    final t = r.tripTitle?.trim();
    final title = t == null || t.isEmpty ? NoticeStrings.aPlan(r.tripKind?.wire == 'event') : t;
    return switch (r.kind) {
      InboxKind.friend => NoticeStrings.friendRequestKind,
      InboxKind.join => NoticeStrings.wantsToJoin(title),
      InboxKind.invite => NoticeStrings.invitedYouTo(title),
    };
  }

  @override
  State<RequestsInboxView> createState() => _RequestsInboxViewState();
}

class _RequestsInboxViewState extends State<RequestsInboxView> {
  RequestsInboxController get c => widget.controller;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    c.start();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - DS.s(200)) c.loadMore();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _answer(RequestInboxRow row, bool accept) async {
    final f = await c.answer(row, accept: accept);
    if (!mounted) return;
    final kind = row.tripKind ?? OutingKind.plan;
    if (f == null) {
      if (accept && row.kind == InboxKind.friend) AppToast.success(NoticeStrings.friendAccepted);
      if (accept && row.kind == InboxKind.invite) AppToast.success(OutingStrings.youJoined(kind));
      return;
    }
    if (RequestsInboxController.isGone(f)) {
      AppToast.info(ErrorMessages.requestClosed);
      return;
    }
    if (await OutingLimitPrompt.show(context, f)) return;
    final line = switch (f) {
      OutingJoinNotOpen(:final type) when type == OutingErrorTypes.tripFull => RequestsStrings.noSeatsToast,
      OutingGenderRefused() => OutingStrings.cannotJoinThis(row.person.firstName, kind),
      OutingReadOnlyFailure() => OutingStrings.readOnly(kind),
      OutingOffline(slow: false) => OutingStrings.offlineAction,
      _ => ErrorMessages.messageFor(f, action: ErrorAction.respondRequest, kind: kind, fallback: OutingStrings.failed),
    };
    if (line != null) AppToast.error(line);
  }

  void _open(RequestInboxRow r) {
    switch (r.kind) {
      case InboxKind.friend:
        if (r.person.userId.isNotEmpty) SocialNav.openTraveller(r.person.userId);
      case InboxKind.join:
        final id = r.tripId;
        if (id != null) OutingNav.openPage(id, openRequests: true);
      case InboxKind.invite:
        final id = r.tripId;
        if (id != null) OutingNav.openPage(id, memberId: r.id);
    }
  }

  Widget _row(RequestInboxRow r) {
    final p = r.person;
    final leaving = c.busy.contains(r.id);
    return AnimatedSize(
      key: RequestsInboxView.rowKey(r.id),
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: leaving
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: DS.gapInsets(l: 14, r: 14, b: 12),
              child: Container(
                padding: DS.all(14),
                decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(InboxFlatRow.radius), boxShadow: OutingRowLook.cardShadow),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Tap3D(
                      onTap: () => _open(r),
                      label: '${p.name.trim()}, ${RequestsInboxView.lineOf(r)}',
                      exclude: true,
                      child: Row(
                        children: [
                          InboxFlatRow.face(BuddyAvatar(initial: p.initial, seed: p.userId, photoUrl: p.photoUrl)),
                          Gap.h(12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(p.name.trim(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                                Text(RequestsInboxView.lineOf(r), maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Gap.v(12),
                    Row(
                      children: [
                        Expanded(child: _AnswerButton(key: RequestsInboxView.declineKey(r.id), label: OutingStrings.decline, primary: false, onTap: () => _answer(r, false))),
                        Gap.h(10),
                        Expanded(child: _AnswerButton(key: RequestsInboxView.acceptKey(r.id), label: OutingStrings.accept, primary: true, onTap: () => _answer(r, true))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _empty() => RefreshIndicator(
        onRefresh: () => c.load(force: true),
        child: ListView(
          key: RequestsInboxView.emptyKey,
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [EmptySectionLine(NotificationInboxStrings.emptyRequests)],
        ),
      );

  @override
  Widget build(BuildContext context) => Obx(() {
        c.busy.length;
        switch (c.state.value) {
          case InboxLoad.idle:
          case InboxLoad.loading:
            return ListView(
              physics: const NeverScrollableScrollPhysics(),
              padding: DS.insets(l: 14, t: 8, r: 14),
              children: [for (var i = 0; i < 4; i++) Padding(padding: DS.gapInsets(b: 10), child: SkeletonBox(height: DS.s(136), borderRadius: DS.circular(InboxFlatRow.radius)))],
            );
          case InboxLoad.offline:
          case InboxLoad.failed:
            return Center(
              child: StateCard.error(
                title: c.state.value == InboxLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
                actionLabel: OutingStrings.retry,
                onAction: c.load,
              ),
            );
          case InboxLoad.ready:
            if (c.visible.isEmpty) return _empty();
            final items = c.rows.toList();
            return RefreshIndicator(
              onRefresh: () => c.load(force: true),
              child: ListView.builder(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: DS.gapInsets(t: 8) + EdgeInsets.only(bottom: widget.bottomPadding),
                itemCount: items.length,
                itemBuilder: (_, i) => _row(items[i]),
              ),
            );
        }
      });
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({super.key, required this.label, required this.primary, required this.onTap});

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    return Tap3D(
      onTap: onTap,
      label: label,
      exclude: true,
      child: Container(
        height: DS.s(44),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary ? null : OutingRowLook.lightFill,
          gradient: primary ? tone.gradient : null,
          borderRadius: DS.circular(22),
          boxShadow: primary ? OutingRowLook.pillGlow(tone) : null,
        ),
        child: Text(label, maxLines: 1, style: Ink3D.text(13, FontWeight.w700, primary ? DesignColors.onPrimary : OutingRowLook.lightInk, letterSpacing: 0)),
      ),
    );
  }
}
