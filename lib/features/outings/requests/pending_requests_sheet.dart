import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../../utils/app_toast.dart';
import '../../social/shared/social_nav.dart';
import '../data/outing_errors.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_strings.dart';
import 'outing_limit_prompt.dart';
import 'outing_requests_controller.dart';
import 'person_row.dart';
import 'requests_strings.dart';

/// Frames 11 / 11b: the owner's pending requests in a fixed-size sheet (`SheetSize.list`, R-U30); rows leave with a size
/// transition and the sheet turns into the empty state after the last one.
class PendingRequestsSheet extends StatefulWidget {
  const PendingRequestsSheet({super.key, required this.tripId, this.kind = OutingKind.plan, this.controller});

  final String tripId;
  final OutingKind kind;
  final OutingRequestsController? controller;

  static const Key sheetKey = ValueKey('pending_requests_sheet');
  static const Key emptyKey = ValueKey('pending_requests_empty');
  static Key acceptKey(String id) => ValueKey('join_accept_$id');
  static Key declineKey(String id) => ValueKey('join_decline_$id');
  static Key rowKey(String id) => ValueKey('join_row_$id');

  static Future<void> show(BuildContext context, String tripId, {OutingKind kind = OutingKind.plan, OutingRequestsController? controller}) =>
      Sheet3D.show<void>(context, builder: (_) => PendingRequestsSheet(tripId: tripId, kind: kind, controller: controller));

  @override
  State<PendingRequestsSheet> createState() => _PendingRequestsSheetState();
}

class _PendingRequestsSheetState extends State<PendingRequestsSheet> {
  late final String _tag = 'pending-requests-${widget.tripId}-${identityHashCode(this)}';
  late final OutingRequestsController c = Get.put(widget.controller ?? OutingRequestsController(tripId: widget.tripId), tag: _tag);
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
    Get.delete<OutingRequestsController>(tag: _tag, force: true);
    super.dispose();
  }

  Future<void> _run(JoinRequestRow row, Future<RequestAction?> Function(JoinRequestRow) act) async {
    final r = await act(row);
    if (!mounted || r == null) return;
    switch (r) {
      case RequestDone():
        break;
      case RequestGone():
        AppToast.info(ErrorMessages.requestClosed);
      case RequestKept(:final failure):
        if (await OutingLimitPrompt.show(context, failure)) return;
        final line = _line(failure, row);
        if (line != null) AppToast.error(line);
    }
  }

  String? _line(OutingFailure f, JoinRequestRow row) => switch (f) {
        OutingJoinNotOpen(:final type) when type == OutingErrorTypes.tripFull => RequestsStrings.noSeatsToast,
        OutingGenderRefused() => OutingStrings.cannotJoinThis(row.person.firstName, widget.kind),
        OutingReadOnlyFailure() => OutingStrings.readOnly(widget.kind),
        OutingOffline(slow: false) => OutingStrings.offlineAction,
        _ => ErrorMessages.messageFor(f, action: ErrorAction.respondRequest, kind: widget.kind, fallback: OutingStrings.failed),
      };

  Widget _row(JoinRequestRow row) {
    final id = row.requestId;
    final leaving = c.busy.contains(id);
    return AnimatedSize(
      key: PendingRequestsSheet.rowKey(id),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: leaving ? const SizedBox(width: double.infinity) : _card(row),
    );
  }

  Widget _card(JoinRequestRow row) {
    final p = row.person;
    final id = row.requestId;
    return Padding(
      padding: DS.gapInsets(b: 12),
      child: OutingPersonRow(
        look: PersonRowLook.card,
        initial: p.initial,
        seed: p.userId,
        photoUrl: p.photoUrl,
        title: PersonLines.title(p.name, p.age),
        sub: PersonLines.sub(p),
        chips: [
          if (row.isFriend) const OutingRowChip(label: OutingStrings.friendsTitle),
          if (row.viaLink) const OutingRowChip(label: OutingStrings.viaLink),
        ],
        onTap: p.userId.isEmpty ? null : () => SocialNav.openTraveller(p.userId),
        below: PillButtonRow(
          gap: 10,
          stackUnder: 200,
          children: [
            WhitePillButton(key: PendingRequestsSheet.declineKey(id), tone: ListingTone.indigo, label: OutingStrings.decline, neutral: true, height: 52, fontSize: GradientPillButton.pairFont, onTap: () => _run(row, c.decline)),
            GradientPillButton(key: PendingRequestsSheet.acceptKey(id), tone: ListingTone.indigo, label: OutingStrings.accept, height: 52, fontSize: GradientPillButton.pairFont, onTap: () => _run(row, c.accept)),
          ],
        ),
      ),
    );
  }

  Widget _empty() => Center(
        key: PendingRequestsSheet.emptyKey,
        child: DefaultTextStyle.merge(
          textAlign: TextAlign.center,
          child: EmptySectionLine(OutingStrings.noRequests, padding: DS.sym(h: 20)),
        ),
      );

  Widget _loading() => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: DS.insets(l: 20, r: 20),
        children: [for (var i = 0; i < 3; i++) Padding(padding: DS.gapInsets(b: 12), child: SkeletonBox(height: DS.s(128), borderRadius: DS.circular(18)))],
      );

  Widget _body() {
    switch (c.state.value) {
      case RequestsLoad.loading:
        return _loading();
      case RequestsLoad.gone:
        return Center(child: StateCard(title: OutingStrings.notAvailableTitle(widget.kind), message: OutingStrings.notAvailableLine, asset: ListingArt.luggage));
      case RequestsLoad.offline:
        return Center(child: StateCard.error(title: OutingStrings.offlineAction, actionLabel: OutingStrings.retry, onAction: c.load));
      case RequestsLoad.failed:
        return Center(child: StateCard.error(title: OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: c.load));
      case RequestsLoad.ready:
        final items = c.items.toList();
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: c.waiting == 0
              ? _empty()
              : ListView.builder(
                  key: const ValueKey('pending_requests_list'),
                  controller: _scroll,
                  padding: DS.insets(l: 20, r: 20),
                  itemCount: items.length,
                  itemBuilder: (_, i) => _row(items[i]),
                ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Sheet3D(
      key: PendingRequestsSheet.sheetKey,
      tone: ListingTone.indigo,
      size: SheetSize.list,
      showClose: false,
      scrollable: false,
      padding: EdgeInsets.zero,
      child: Obx(() {
        c.busy.length;
        final n = c.waiting;
        final ready = c.state.value == RequestsLoad.ready;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: DS.s(46), height: DS.s(5), decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(3)))),
            Gap.v(14),
            Padding(
              padding: DS.insets(l: 20, r: 20),
              child: Semantics(
                header: true,
                child: Row(
                  children: [
                    const ExcludeSemantics(child: Art3D(asset: ListingArt.clipboard, size: 26, shadowBlur: 2, shadowOffset: Offset(1, 2))),
                    Gap.h(10),
                    Expanded(
                      child: Text(OutingStrings.pendingRequests(n), maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(20, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                    ),
                  ],
                ),
              ),
            ),
            Gap.v(14),
            Expanded(child: _body()),
            if (ready && n > 0)
              Padding(
                padding: DS.insets(l: 20, t: 4, r: 20),
                child: Text(OutingStrings.acceptedJoinChat, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              ),
          ],
        );
      }),
    );
  }
}
