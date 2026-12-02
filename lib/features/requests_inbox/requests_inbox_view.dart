import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../../utils/app_toast.dart';
import '../buddy/notices/notice_strings.dart';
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
    if (await OutingLimitPrompt.show(context, f)) return;
    AppToast.error(switch (f) {
      OutingJoinNotOpen(:final type) when type == OutingErrorTypes.tripFull => RequestsStrings.noSeatsToast,
      OutingGenderRefused() => OutingStrings.cannotJoinThis(row.person.firstName, kind),
      OutingReadOnlyFailure() => OutingStrings.readOnly(kind),
      OutingOffline() => OutingStrings.offlineAction,
      _ => OutingStrings.failed,
    });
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
              padding: DS.gapInsets(l: 20, r: 20, b: 10),
              child: OutingPersonRow(
                look: PersonRowLook.card,
                initial: p.initial,
                seed: p.userId,
                photoUrl: p.photoUrl,
                title: PersonLines.title(p.name, p.age),
                sub: RequestsInboxView.lineOf(r),
                onTap: () => _open(r),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OutingRowPill(key: RequestsInboxView.declineKey(r.id), label: OutingStrings.decline, kind: RowPillKind.light, onTap: () => _answer(r, false)),
                    Gap.h(8),
                    OutingRowPill(key: RequestsInboxView.acceptKey(r.id), label: OutingStrings.accept, onTap: () => _answer(r, true)),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _empty() => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Center(
              key: RequestsInboxView.emptyKey,
              child: Padding(
                padding: DS.insets(l: 30, t: 20, r: 30, b: 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: DS.s(84),
                      height: DS.s(84),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: ListingTone.indigo.g2.withValues(alpha: Alpha.tint)),
                      child: const ExcludeSemantics(child: Art3D(asset: ListingArt.clipboard, size: 42, shadowBlur: 2, shadowOffset: Offset(1, 2))),
                    ),
                    Gap.v(14),
                    Text(NoticeStrings.noRequestsTitle, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                    Gap.v(4),
                    Text(NoticeStrings.noRequestsLine, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                  ],
                ),
              ),
            ),
          ),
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
              padding: DS.insets(l: 20, t: 8, r: 20),
              children: [for (var i = 0; i < 4; i++) Padding(padding: DS.gapInsets(b: 10), child: SkeletonBox(height: DS.s(74), borderRadius: DS.circular(20)))],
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
