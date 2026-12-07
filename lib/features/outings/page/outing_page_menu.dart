import 'package:flutter/material.dart';

import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../services/api_service.dart';
import '../../../utils/app_toast.dart';
import '../../buddy/buddies/buddies_strings.dart';
import '../../buddy/buddies/buddy_feedback.dart';
import '../../buddy/buddies/data/buddies_api.dart';
import '../../buddy/buddies/models/buddy_models.dart';
import '../../buddy/buddies/widgets/block_dialog.dart';
import '../../buddy/buddies/widgets/report_sheet.dart';
import '../../buddy/shared/buddy_api_base.dart';
import '../../buddy/shared/buddy_look.dart';
import '../../buddy/shared/buddy_result.dart';
import '../../buddy/shared/models/person_models.dart';
import '../../buddy/shared/strings_shared.dart';
import '../../buddy/shared/widgets/buddy_confirm_box.dart';
import '../../buddy/sharing/widgets/trip_delete_flow.dart';
import '../../social/c/chat/chat_mute.dart';
import '../../social/c/chat/chat_strings_outing.dart';
import '../../social/shared/post_removal.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/outing_errors.dart';
import '../data/outing_join_repository.dart';
import '../data/outing_repository.dart';
import '../invite/invite_link_sheet.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_strings.dart';
import '../requests/outing_members_sheet.dart';

/// Rows of the page menu per role (frames C5a owner, C5b member, C5c visitor); merged from `own_post_menu.dart` and
/// `trip_post_actions.dart` (`PostRemovalRule`, delete, report, block kept).
enum OutingMenuItem { edit, members, inviteLink, delete, leave, mute, report, cancelRequest, block }

abstract final class OutingMenuRules {
  static List<OutingMenuItem> of(Outing o, {OutingViewer? viewer, bool hasChat = false}) {
    final role = viewer?.role ?? _role(o);
    switch (role) {
      case OutingViewerRole.owner:
        return [if (!o.isCompleted) OutingMenuItem.edit, OutingMenuItem.members, if (o.visibility != OutingVisibility.public && !o.isCompleted) OutingMenuItem.inviteLink, OutingMenuItem.delete];
      case OutingViewerRole.member:
        return [OutingMenuItem.members, OutingMenuItem.leave, if (hasChat) OutingMenuItem.mute, OutingMenuItem.report];
      case OutingViewerRole.invitee:
      case OutingViewerRole.visitor:
        final requested = o.myState == OutingMyState.requested || (viewer?.canCancelRequest ?? false);
        return [if (requested) OutingMenuItem.cancelRequest, OutingMenuItem.report, OutingMenuItem.block];
    }
  }

  static OutingViewerRole _role(Outing o) => switch (o.myState) {
        OutingMyState.owner => OutingViewerRole.owner,
        OutingMyState.member => OutingViewerRole.member,
        OutingMyState.invited => OutingViewerRole.invitee,
        _ => OutingViewerRole.visitor,
      };

  /// Menu rows off on a locked outing: the owner keeps Members and Delete; Edit and Invite link wait.
  static bool enabled(OutingMenuItem item, Outing o) => !(o.isLocked && (item == OutingMenuItem.edit || item == OutingMenuItem.inviteLink));

  /// Other travellers on it (the owner is counted in goingCount).
  static int others(Outing o) => o.goingCount > 1 ? o.goingCount - 1 : 0;
}

/// The three dots of the outing page (seam of LANES 2.4). [page] gives the chat room and the viewer when the page has them.
abstract final class OutingPageMenu {
  static Future<void> show(
    BuildContext context,
    Outing outing, {
    OutingPage? page,
    Rect? anchor,
    VoidCallback? onChanged,
    VoidCallback? onDeleted,
    VoidCallback? onLeft,
    VoidCallback? onBlocked,
    OutingRepository? repo,
    OutingJoinRepository? join,
  }) async {
    final roomId = page?.member?.chatRoomId ?? '';
    final items = OutingMenuRules.of(outing, viewer: page?.viewer, hasChat: roomId.isNotEmpty);
    final muted = ChatMute.of(roomId) ?? false;
    final k = outing.kind;
    final ctx = _Ctx(context, outing, page, onChanged, onDeleted, onLeft, onBlocked, repo ?? OutingRepository.instance, join ?? OutingJoinRepository.instance);
    MenuItem3D row(OutingMenuItem i) {
      final on = OutingMenuRules.enabled(i, outing);
      VoidCallback? tap(Future<void> Function() run) => on ? () => run() : null;
      return switch (i) {
        OutingMenuItem.edit => MenuItem3D(label: OutingStrings.editItem(k), icon: Icons.edit_rounded, onTap: tap(ctx.edit)),
        OutingMenuItem.members => MenuItem3D(label: OutingStrings.members, icon: Icons.group_rounded, onTap: tap(ctx.members)),
        OutingMenuItem.inviteLink => MenuItem3D(label: OutingStrings.inviteLink, icon: Icons.link_rounded, onTap: tap(ctx.inviteLink)),
        OutingMenuItem.delete => MenuItem3D(label: OutingStrings.deleteItem(k), icon: Icons.delete_outline_rounded, danger: true, onTap: tap(ctx.delete)),
        OutingMenuItem.leave => MenuItem3D(label: OutingStrings.leaveItem(k), icon: Icons.logout_rounded, danger: true, onTap: tap(ctx.leave)),
        OutingMenuItem.mute => MenuItem3D(
            label: muted ? ChatStrings.unmuteChat : OutingStrings.muteChat,
            icon: muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
            onTap: tap(() => ctx.mute(roomId, !muted)),
          ),
        OutingMenuItem.report => MenuItem3D(label: OutingStrings.reportItem(k), icon: Icons.flag_outlined, danger: true, onTap: tap(ctx.report)),
        OutingMenuItem.cancelRequest => MenuItem3D(label: OutingStrings.cancelRequest, icon: Icons.undo_rounded, onTap: tap(ctx.cancelRequest)),
        OutingMenuItem.block => MenuItem3D(label: OutingStrings.blockPerson, icon: Icons.block_rounded, danger: true, onTap: tap(ctx.block)),
      };
    }

    await showMenu3D(context, anchor: anchor ?? _defaultAnchor(context), width: 222, items: [for (final i in items) row(i)]);
  }

  /// The same report path for the menu row and the cover button.
  static Future<void> report(BuildContext context, String tripId, OutingKind kind, {VoidCallback? onBlocked}) async {
    final outcome = await ReportOutingDialog.show(context, tripId: tripId, kind: kind);
    if (outcome == ReportOutcome.reportedAndBlocked) {
      onBlocked?.call();
    } else if (outcome == ReportOutcome.reported) {
      AppToast.success(OutingStrings.reportThanks);
    }
  }

  static Rect _defaultAnchor(BuildContext context) {
    final box = context.findRenderObject();
    if (box is RenderBox && box.hasSize && box.size.width < MediaQuery.sizeOf(context).width / 2) return box.localToGlobal(Offset.zero) & box.size;
    final w = MediaQuery.sizeOf(context).width;
    final top = MediaQuery.paddingOf(context).top;
    return Rect.fromLTWH(w - DS.s(16) - DS.s(44), top + DS.s(40), DS.s(44), DS.s(44));
  }

  /// C5d: delete waits until the other travellers are removed.
  static Future<void> showRemoveMembersFirst(BuildContext context, OutingKind kind) => Dialog3D.show<void>(
        context,
        builder: (c) => Dialog3D(
          tone: OutingLook.tone(kind),
          title: OutingStrings.removeMembersFirstTitle,
          body: OutingStrings.removeMembersFirstLine(kind),
          primaryLabel: OutingStrings.ok,
          primaryKey: const ValueKey('outing_menu_members_first_ok'),
          onPrimary: () => Navigator.of(c).pop(),
        ),
      );

  /// C5e: confirm before leaving.
  static Future<bool> confirmLeave(BuildContext context, OutingKind kind) async =>
      await Dialog3D.show<bool>(
        context,
        builder: (c) => Dialog3D(
          tone: OutingLook.tone(kind),
          title: OutingStrings.leaveTitle(kind),
          body: OutingStrings.leaveLine,
          primaryLabel: OutingStrings.leave,
          primaryDanger: true,
          primaryKey: const ValueKey('outing_menu_leave_confirm'),
          onPrimary: () => Navigator.of(c).pop(true),
          secondaryLabel: OutingStrings.cancel,
          onSecondary: () => Navigator.of(c).pop(false),
        ),
      ) ==
      true;

  static Future<bool> confirmDelete(BuildContext context, OutingKind kind) async =>
      await Dialog3D.show<bool>(
        context,
        builder: (c) => Dialog3D(
          tone: OutingLook.tone(kind),
          title: OutingStrings.deleteTitle(kind),
          body: OutingStrings.deleteLine,
          primaryLabel: OutingStrings.delete,
          primaryDanger: true,
          primaryKey: const ValueKey('outing_menu_delete_confirm'),
          onPrimary: () => Navigator.of(c).pop(true),
          secondaryLabel: OutingStrings.cancel,
          onSecondary: () => Navigator.of(c).pop(false),
        ),
      ) ==
      true;
}

class _Ctx {
  _Ctx(this.context, this.outing, this.page, this.onChanged, this.onDeleted, this.onLeft, this.onBlocked, this.repo, this.join);

  final BuildContext context;
  final Outing outing;
  final OutingPage? page;
  final VoidCallback? onChanged;
  final VoidCallback? onDeleted;
  final VoidCallback? onLeft;
  final VoidCallback? onBlocked;
  final OutingRepository repo;
  final OutingJoinRepository join;

  OutingKind get k => outing.kind;

  void _toast(OutingFailure f, {ErrorAction action = ErrorAction.general}) {
    final line = switch (f) {
      OutingOffline(slow: false) => OutingStrings.offlineAction,
      OutingReadOnlyFailure() => OutingStrings.readOnly(k),
      OutingLocked() => OutingStrings.lockedToast(k),
      _ => ErrorMessages.messageFor(f, action: action, kind: k, fallback: OutingStrings.failed),
    };
    if (line != null) AppToast.error(line);
  }

  Future<void> edit() async {
    await OutingNav.openEdit(outing.tripId);
    onChanged?.call();
  }

  Future<void> members() async {
    if (!context.mounted) return;
    await OutingMembersSheet.show(context, outing.tripId, outing: outing, repo: repo);
    onChanged?.call();
  }

  Future<void> inviteLink() async {
    if (!context.mounted) return;
    await InviteLinkSheet.show(context, outing.tripId, kind: k, seats: outing.seats, genderLimited: outing.joinGender != JoinGender.anyone, repo: repo);
  }

  Future<void> delete() async {
    if (!context.mounted) return;
    if (PostRemovalRule.forDelete(otherMembers: OutingMenuRules.others(outing)) != null) {
      await OutingPageMenu.showRemoveMembersFirst(context, k);
      return;
    }
    if (!await OutingPageMenu.confirmDelete(context, k) || !context.mounted) return;
    final r = await repo.delete(outing.tripId);
    if (!context.mounted) return;
    switch (r) {
      case OutingOk<void>():
        SocialMeController.maybe?.invalidate();
        onDeleted?.call();
      case OutingErr<void>(:final failure):
        if (failure is OutingRemoveMembersFirst) {
          await OutingPageMenu.showRemoveMembersFirst(context, k);
          onChanged?.call();
        } else if (failure.type == OutingErrorTypes.tripHasOpenBalances) {
          await TripDeleteFlow.settleFirst(context, outing.tripId, const []);
        } else {
          _toast(failure, action: ErrorAction.delete);
        }
    }
  }

  Future<void> leave() async {
    if (!context.mounted || !await OutingPageMenu.confirmLeave(context, k)) return;
    final r = await repo.leave(outing.tripId);
    switch (r) {
      case OutingOk<void>():
        SocialMeController.maybe?.invalidate();
        onLeft?.call();
      case OutingErr<void>(:final failure):
        _toast(failure);
    }
  }

  Future<void> mute(String roomId, bool muted) async {
    if (roomId.isEmpty) return;
    final f = await ChatMute.set(roomId, muted, repo: repo);
    if (f == null) {
      AppToast.success(muted ? OutingStrings.notificationsMuted : OutingStrings.notificationsOn);
    } else {
      _toast(f);
    }
  }

  Future<void> report() async {
    if (!context.mounted) return;
    await OutingPageMenu.report(context, outing.tripId, k, onBlocked: onBlocked);
  }

  Future<void> cancelRequest() async {
    final r = await join.cancel(outing.tripId);
    switch (r) {
      case OutingOk<void>():
        AppToast.success(OutingStrings.requestCancelled);
        SocialMeController.maybe?.invalidate();
        onChanged?.call();
      case OutingErr<void>(:final failure):
        _toast(failure);
    }
  }

  Future<void> block() async {
    if (!context.mounted) return;
    final o = outing.owner;
    final person = BuddyPerson(userId: o.userId, name: o.name, username: o.username, initial: o.initial, photoUrl: o.photoUrl);
    if (await BlockDialog.show(context, person: person, contextName: OutingReportApi.contextOf(k))) onBlocked?.call();
  }
}

/// `POST /social/reports {scope: "Plan" | "Event" | "Ride", tripId, reasonId, note, alsoBlock}` (the old `TripPost` scope is gone).
class OutingReportApi {
  const OutingReportApi();

  static String contextOf(OutingKind k) => switch (k) {
        OutingKind.plan => 'Plan',
        OutingKind.event => 'Event',
        OutingKind.ride => 'Ride',
      };

  Future<BuddyResult<void>> report(String tripId, OutingKind kind, {required String reasonId, String? note, bool alsoBlock = false}) =>
      BuddyApiBase.run(() async => ApiService.post('/social/reports', {
            'scope': contextOf(kind),
            'tripId': tripId,
            'reasonId': reasonId,
            'note': ?note,
            'alsoBlock': alsoBlock,
          }));
}

/// Report a plan or event (moved from `ReportTripPostDialog` of `trip_post_actions.dart`): reasons, optional note, also block.
class ReportOutingDialog extends StatefulWidget {
  const ReportOutingDialog({super.key, required this.tripId, required this.kind, required this.reasons, this.api = const OutingReportApi()});

  final String tripId;
  final OutingKind kind;
  final List<ReportReason> reasons;
  final OutingReportApi api;

  static Future<ReportOutcome?> show(BuildContext context, {required String tripId, required OutingKind kind, OutingReportApi api = const OutingReportApi()}) async {
    final rs = await const BuddiesApi().reportReasons();
    if (!context.mounted) return null;
    final reasons = rs.valueOrNull;
    if (reasons == null || reasons.isEmpty) {
      BuddyFeedback.writeFailed(rs);
      return null;
    }
    return Dialog3D.show<ReportOutcome>(context, builder: (_) => ReportOutingDialog(tripId: tripId, kind: kind, reasons: reasons, api: api));
  }

  @override
  State<ReportOutingDialog> createState() => _ReportOutingDialogState();
}

class _ReportOutingDialogState extends State<ReportOutingDialog> {
  String? _reasonId;
  bool _alsoBlock = false;
  bool _busy = false;
  String? _error;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reasonId;
    if (reason == null) {
      setState(() => _error = BuddiesStrings.pickReason);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final note = _note.text.trim();
    final r = await widget.api.report(widget.tripId, widget.kind, reasonId: reason, note: note.isEmpty ? null : note, alsoBlock: _alsoBlock);
    if (!mounted) return;
    setState(() => _busy = false);
    if (r is BuddyOk<void>) {
      Navigator.of(context).pop(_alsoBlock ? ReportOutcome.reportedAndBlocked : ReportOutcome.reported);
    } else {
      BuddyFeedback.writeFailed(r, action: ErrorAction.reportPerson);
    }
  }

  @override
  Widget build(BuildContext context) => BuddyConfirmBox.box(
        art: BuddyArt.warning,
        title: OutingStrings.reportItem(widget.kind),
        cancelLabel: BuddySharedStrings.cancel,
        confirmLabel: OutingStrings.sendReport,
        confirmKind: ConfirmKind.danger,
        busy: _busy,
        onCancel: () => Navigator.of(context).pop(),
        onConfirm: _send,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${OutingStrings.reportLine} ${OutingStrings.reportNotTold}', textAlign: TextAlign.center, style: Ink3D.text(13.5, FontWeight.w400, BuddyLook.subText, height: 1.5, letterSpacing: 0)),
            Gap.v(14),
            ReasonChips(reasons: widget.reasons, selectedId: _reasonId, onPick: _busy ? null : (id) => setState(() => _reasonId = id)),
            if (widget.reasons.any((r) => r.id == _reasonId && r.isOther)) ...[Gap.v(10), ReportNoteField(controller: _note)],
            Gap.v(12),
            TickRow(label: BuddiesStrings.alsoBlock, checked: _alsoBlock, onTap: _busy ? null : () => setState(() => _alsoBlock = !_alsoBlock)),
            if (_error != null) ...[Gap.v(10), ErrorLine(text: _error!)],
          ],
        ),
      );
}
