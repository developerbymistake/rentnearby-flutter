import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../../../config/app_routes.dart';
import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../services/notification_service.dart';
import '../../../utils/app_toast.dart';
import '../../face/face_gate.dart';
import '../../face/face_gate_strings.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/outing_errors.dart';
import '../data/outing_join_repository.dart';
import '../data/outing_repository.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_rules.dart';
import '../page/sections/outing_fab.dart';
import '../outing_strings.dart';
import 'outing_limit_prompt.dart';
import 'requests_strings.dart';

/// Every look of the traveller button (frames J2a-J2g, 11c, 11d, V4). Owner, member and an ended outing show none.
enum JoinCtaState { hidden, request, pending, join, invited, cannotGender, noGender, full, requestsFull, askAgain, closed, cannotRejoin, readOnly }

/// Pure state switch (copied from the CTA switch of `trip_post_screen.dart:406-460`, RR-10, and moved to the new wire).
abstract final class JoinCtaRules {
  /// [viewerGender] null = the profile is not loaded yet: never the "add your gender" line, the gender line instead.
  static JoinCtaState of(Outing o, OutingViewer? v, {String? viewerGender}) {
    final role = v?.role;
    if (o.isOwner || role == OutingViewerRole.owner) return JoinCtaState.hidden;
    if (o.myState == OutingMyState.member || role == OutingViewerRole.member) return JoinCtaState.hidden;
    if (o.isCompleted) return JoinCtaState.hidden;
    if (role == OutingViewerRole.invitee || o.myState == OutingMyState.invited) return JoinCtaState.invited;
    if (o.isReadOnly) return JoinCtaState.readOnly;
    if (o.myState == OutingMyState.requested || (v?.canCancelRequest ?? false)) return JoinCtaState.pending;
    if (v?.canJoin ?? false) return JoinCtaState.join;
    final reason = v?.notOpenReason;
    if (reason != null) return _reason(reason, o, viewerGender);
    if (v != null && !v.canRequest) return JoinCtaState.hidden;
    if (o.myState == OutingMyState.notOpen) return o.seatsLeft <= 0 ? JoinCtaState.full : JoinCtaState.closed;
    if (o.seatsLeft <= 0) return JoinCtaState.full;
    if (o.joinGender == JoinGender.anyone) return JoinCtaState.request;
    if (viewerGender == null) return v == null ? JoinCtaState.cannotGender : JoinCtaState.request;
    if (!_hasGender(viewerGender)) return JoinCtaState.noGender;
    if (!OutingRules.canJoinByGender(joinGender: o.joinGender.wire, viewerGender: viewerGender, underReview: false)) return JoinCtaState.cannotGender;
    return JoinCtaState.request;
  }

  static bool _hasGender(String? g) {
    final s = (g ?? '').toLowerCase();
    return s == 'male' || s == 'female' || s == 'other';
  }

  static JoinCtaState _reason(NotOpenReason r, Outing o, String? viewerGender) => switch (r) {
        NotOpenReason.full => JoinCtaState.full,
        NotOpenReason.gender => viewerGender == null || _hasGender(viewerGender) ? JoinCtaState.cannotGender : JoinCtaState.noGender,
        NotOpenReason.requestsFull => JoinCtaState.requestsFull,
        NotOpenReason.closed => JoinCtaState.closed,
        NotOpenReason.askAgainLater => JoinCtaState.askAgain,
        NotOpenReason.cannotRejoin => JoinCtaState.cannotRejoin,
      };

  /// A refusal that says the outing changed under the viewer: the button shows the new state at once.
  static JoinCtaState? fromFailure(OutingFailure f) => switch (f.type) {
        OutingErrorTypes.tripFull => JoinCtaState.full,
        OutingErrorTypes.tripRequestsFull => JoinCtaState.requestsFull,
        OutingErrorTypes.alreadyRequested => JoinCtaState.pending,
        OutingErrorTypes.askAgainLater => JoinCtaState.askAgain,
        OutingErrorTypes.cannotRejoin => JoinCtaState.cannotRejoin,
        OutingErrorTypes.joinClosed => JoinCtaState.closed,
        OutingErrorTypes.tripGenderMismatch || OutingErrorTypes.genderRuleRefused => JoinCtaState.cannotGender,
        OutingErrorTypes.outingReadOnly || OutingErrorTypes.outingHidden => JoinCtaState.readOnly,
        OutingErrorTypes.alreadyMember || OutingErrorTypes.tripCompleted => JoinCtaState.hidden,
        _ => null,
      };

  static int daysUntil(DateTime? at, DateTime now) {
    if (at == null) return 1;
    final h = at.difference(now).inHours;
    return h <= 24 ? 1 : (h / 24).ceil();
  }
}

/// Set by the outing page: true once it scrolled, and the join button becomes round.
class JoinCtaCollapse extends InheritedWidget {
  const JoinCtaCollapse({super.key, required this.collapsed, required super.child});

  final ValueListenable<bool> collapsed;

  static ValueListenable<bool>? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<JoinCtaCollapse>()?.collapsed;

  @override
  bool updateShouldNotify(JoinCtaCollapse old) => !identical(old.collapsed, collapsed);
}

/// The floating join button of the outing page (seam of LANES 2.4). [viewer] is the page's `OutingPage.viewer`; without it the
/// state comes from the card alone. One tap posts `note: null` (R-U6); `JoinRequestLimit` opens L10 with no CTA change (RC-15).
class JoinCta extends StatefulWidget {
  const JoinCta({super.key, required this.outing, required this.onChanged, this.viewer, this.join, this.reads});

  final Outing outing;
  final VoidCallback onChanged;
  final OutingViewer? viewer;
  final OutingJoinRepository? join;
  final OutingRepository? reads;

  static const Key buttonKey = ValueKey('join_cta_button');
  static const Key noteKey = ValueKey('join_cta_note');
  static const Key acceptInviteKey = ValueKey('join_cta_accept_invite');
  static const Key declineInviteKey = ValueKey('join_cta_decline_invite');
  static const Key editProfileKey = ValueKey('join_cta_edit_profile');

  @override
  State<JoinCta> createState() => _JoinCtaState();
}

class _JoinCtaState extends State<JoinCta> {
  late OutingJoinRepository _join = widget.join ?? OutingJoinRepository.instance;
  late OutingRepository _reads = widget.reads ?? OutingRepository.instance;
  String _clientRequestId = const Uuid().v4();
  JoinCtaState? _override;
  DateTime? _availableAt;
  bool _busy = false;

  @override
  void didUpdateWidget(JoinCta old) {
    super.didUpdateWidget(old);
    _join = widget.join ?? OutingJoinRepository.instance;
    _reads = widget.reads ?? OutingRepository.instance;
    if (!identical(old.outing, widget.outing) || !identical(old.viewer, widget.viewer)) {
      _override = null;
      _availableAt = null;
    }
  }

  OutingKind get _kind => widget.outing.kind;

  DateTime get _now => SocialMeController.maybe?.serverNow() ?? DateTime.now().toUtc();

  JoinCtaState _state(String? gender) => _override ?? JoinCtaRules.of(widget.outing, widget.viewer, viewerGender: gender);

  Future<void> _send() async {
    if (_busy) return;
    if (!await FaceGate.ensure(FaceGateReason.join, context)) return;
    if (!mounted) return;
    setState(() => _busy = true);
    final r = await _join.send(widget.outing.tripId, clientRequestId: _clientRequestId);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case OutingOk<JoinResult>(:final value):
        FaceGate.noteAccepted();
        NotificationService.askAtGoodMoment();
        _clientRequestId = const Uuid().v4();
        if (value.joined) {
          AppToast.success(OutingStrings.youJoined(_kind));
          setState(() => _override = JoinCtaState.hidden);
        } else {
          AppToast.success(OutingStrings.requestSent);
          setState(() => _override = JoinCtaState.pending);
        }
        SocialMeController.maybe?.invalidate();
        widget.onChanged();
      case OutingErr<JoinResult>(:final failure):
        await _refused(failure);
    }
  }

  Future<void> _refused(OutingFailure f) async {
    if (await OutingLimitPrompt.show(context, f, kind: _kind)) return;
    if (!mounted) return;
    final next = JoinCtaRules.fromFailure(f);
    if (next != null) {
      setState(() {
        _override = next;
        if (f is OutingJoinNotOpen) _availableAt = f.availableAt;
      });
      widget.onChanged();
      if (f.type == OutingErrorTypes.tripCompleted) ErrorMessages.show(f, kind: _kind);
      return;
    }
    switch (f) {
      case OutingNotFound():
        AppToast.error(OutingStrings.notAvailableTitle(_kind));
        widget.onChanged();
      case OutingOffline(slow: false):
        AppToast.error(OutingStrings.offlineAction);
      default:
        ErrorMessages.show(f, kind: _kind, fallback: OutingStrings.couldNotSend);
    }
  }

  Future<void> _cancelMenu(BuildContext anchorContext) async {
    final box = anchorContext.findRenderObject() as RenderBox?;
    if (box == null) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    await showMenu3D(context, anchor: rect, width: 222, items: [MenuItem3D(label: OutingStrings.cancelRequest, icon: Icons.undo_rounded, onTap: _cancel)]);
  }

  Future<void> _cancel() async {
    if (_busy) return;
    setState(() => _busy = true);
    final r = await _join.cancel(widget.outing.tripId);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case OutingOk<void>():
        AppToast.success(OutingStrings.requestCancelled);
        setState(() => _override = JoinCtaState.request);
        SocialMeController.maybe?.invalidate();
        widget.onChanged();
      case OutingErr<void>(:final failure):
        if (failure is OutingOffline && !failure.slow) {
          AppToast.error(OutingStrings.offlineAction);
        } else {
          ErrorMessages.show(failure, kind: _kind, fallback: OutingStrings.failed);
          widget.onChanged();
        }
    }
  }

  Future<void> _answerInvite(bool accept) async {
    final memberId = widget.viewer?.inviteMemberId;
    if (_busy || memberId == null) return;
    setState(() => _busy = true);
    final r = accept ? await _reads.acceptInvite(memberId) : await _reads.declineInvite(memberId);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case OutingOk<void>():
        AppToast.success(accept ? OutingStrings.youJoined(_kind) : RequestsStrings.inviteDeclined);
        setState(() => _override = JoinCtaState.hidden);
        SocialMeController.maybe?.invalidate();
        widget.onChanged();
      case OutingErr<void>(:final failure):
        await _refused(failure);
    }
  }

  String? _note(JoinCtaState s) {
    final o = widget.outing;
    return switch (s) {
      JoinCtaState.pending => OutingStrings.ownerWillAnswer,
      JoinCtaState.join => RequestsStrings.friendsNote(_kind, o.owner.firstName),
      JoinCtaState.cannotGender => OutingStrings.genderOnly(_kind, o.joinGender),
      JoinCtaState.noGender => RequestsStrings.addGenderToJoin(_kind),
      JoinCtaState.full => OutingStrings.noSeatsLeft(_kind),
      JoinCtaState.requestsFull => OutingStrings.manyRequestsWaiting,
      JoinCtaState.askAgain => OutingStrings.askAgainInDays(JoinCtaRules.daysUntil(_availableAt ?? widget.viewer?.availableAt, _now)),
      JoinCtaState.closed => OutingStrings.notTakingPeople(_kind),
      JoinCtaState.cannotRejoin => OutingStrings.cannotJoinAgain(_kind),
      JoinCtaState.readOnly => OutingStrings.readOnly(_kind),
      _ => null,
    };
  }

  String _label(JoinCtaState s) => switch (s) {
        JoinCtaState.request => OutingStrings.requestToJoin,
        JoinCtaState.pending => OutingStrings.requestPending,
        JoinCtaState.join => OutingStrings.join,
        JoinCtaState.full => OutingStrings.full,
        JoinCtaState.requestsFull => OutingStrings.notTakingRequests,
        JoinCtaState.askAgain => OutingStrings.askAgainLater,
        JoinCtaState.closed => OutingStrings.closed,
        _ => OutingStrings.cannotJoin,
      };

  Widget _noteChip(JoinCtaState s, String text) {
    final chip = Container(
      key: JoinCta.noteKey,
      padding: DS.sym(h: 14, v: 6),
      decoration: BoxDecoration(color: JoinCtaLook.noteFill, borderRadius: DS.circular(14), boxShadow: JoinCtaLook.noteShadow),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: text),
          if (s == JoinCtaState.noGender) ...[
            const TextSpan(text: ' '),
            TextSpan(text: OutingStrings.editProfile, style: Ink3D.text(12.5, FontWeight.w700, ListingTone.indigo.text, letterSpacing: 0)),
          ],
        ]),
        textAlign: TextAlign.center,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: Ink3D.text(12.5, FontWeight.w600, JoinCtaLook.noteInk, letterSpacing: 0),
      ),
    );
    if (s != JoinCtaState.noGender) return chip;
    return Tap3D(tapKey: JoinCta.editProfileKey, onTap: () => Get.toNamed(AppRoutes.editProfile), label: OutingStrings.editProfile, child: chip);
  }

  Widget _fab(JoinCtaState s) {
    final live = s == JoinCtaState.request || s == JoinCtaState.join;
    final pending = s == JoinCtaState.pending;
    final tone = OutingLook.tone(_kind);
    final button = GradientPillButton(
      key: JoinCta.buttonKey,
      tone: tone,
      label: _label(s),
      icon: pending ? Icons.hourglass_top_rounded : null,
      onTap: live ? _send : null,
      enabled: live,
      loading: _busy,
      expand: false,
      height: OutingLook.fab,
      offColor: JoinCtaLook.offFill,
      offLabelColor: JoinCtaLook.offInk,
      shadows: OutingLook.fabGlow(tone),
      semanticsLabel: _label(s),
    );
    if (!pending) return button;
    return Builder(
      builder: (anchor) => Tap3D(onTap: _busy ? null : () => _cancelMenu(anchor), label: '${OutingStrings.requestPending}. ${OutingStrings.cancelRequest}', exclude: true, child: button),
    );
  }

  Widget _round(JoinCtaState s) {
    final live = s == JoinCtaState.request || s == JoinCtaState.join;
    final pending = s == JoinCtaState.pending;
    final tone = OutingLook.tone(_kind);
    final fg = live ? Colors.white : JoinCtaLook.offInk;
    final circle = Container(
      width: DS.s(OutingLook.fabRound),
      height: DS.s(OutingLook.fabRound),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: live ? tone.gradient : null,
        color: live ? null : JoinCtaLook.offFill,
        boxShadow: live ? OutingLook.fabGlow(tone) : null,
      ),
      child: _busy
          ? SizedBox(width: DS.s(20), height: DS.s(20), child: CircularProgressIndicator(strokeWidth: DS.s(2), color: fg))
          : Icon(live ? Icons.person_add_alt_1_rounded : (pending ? Icons.hourglass_top_rounded : Icons.lock_rounded), size: DS.s(24), color: fg),
    );
    return Builder(
      builder: (anchor) => Tap3D(
        key: JoinCta.buttonKey,
        onTap: _busy ? null : (live ? _send : (pending ? () => _cancelMenu(anchor) : null)),
        label: pending ? '${OutingStrings.requestPending}. ${OutingStrings.cancelRequest}' : _label(s),
        exclude: true,
        child: circle,
      ),
    );
  }

  Widget _inviteBar() {
    final first = widget.outing.owner.firstName;
    final tone = OutingLook.tone(_kind);
    return Container(
      key: const ValueKey('join_cta_invite_bar'),
      padding: DS.insets(l: 16, t: 14, r: 16, b: 14),
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: JoinCtaLook.barShadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(text: first, style: Ink3D.text(14.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              TextSpan(text: OutingStrings.invitedYou(first, _kind).substring(first.length)),
            ]),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: Ink3D.text(14.5, FontWeight.w400, Ink3D.title, letterSpacing: 0),
          ),
          Gap.v(10),
          FitOrWrapRow(
            spacing: 10,
            minChildWidth: 110,
            children: [
              WhitePillButton(key: JoinCta.declineInviteKey, tone: tone, label: OutingStrings.decline, height: JoinCtaLook.barPill, fontSize: JoinCtaLook.declineFont, onTap: _busy ? null : () => _answerInvite(false)),
              GradientPillButton(key: JoinCta.acceptInviteKey, tone: tone, label: OutingStrings.accept, height: JoinCtaLook.barPill, fontSize: JoinCtaLook.acceptFont, loading: _busy, onTap: _busy ? null : () => _answerInvite(true)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = SocialMeController.maybe;
    final collapsed = JoinCtaCollapse.of(context);
    if (me == null) return _body(null, collapsed);
    return Obx(() => _body(me.profile?.gender, collapsed));
  }

  Widget _body(String? gender, ValueListenable<bool>? collapsed) {
    final s = _state(gender);
    if (s == JoinCtaState.hidden) return const SizedBox.shrink();
    if (s == JoinCtaState.invited) return _inviteBar();
    // The "add your gender" note carries the Edit profile link, so that state stays open.
    if (collapsed == null || s == JoinCtaState.noGender) return _bar(s, false);
    return ValueListenableBuilder<bool>(valueListenable: collapsed, builder: (_, round, _) => FabMorph(round: round, child: _bar(s, round)));
  }

  Widget _bar(JoinCtaState s, bool round) {
    if (round) return _round(s);
    final note = _note(s);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (note != null) ...[_noteChip(s, note), Gap.v(8)],
        _fab(s),
      ],
    );
  }
}

/// Raw colours of the mock `.fab.pend`, `.fnote` and V4 bar.
abstract final class JoinCtaLook {
  static const Color offFill = Color(0xFFD9DBE6);
  static const Color offInk = Color(0xFF6B7088);
  static const Color noteFill = Color(0xEBFFFFFF);
  static const Color noteInk = Color(0xFF4A5A61);
  static const double barPill = 46;
  static const double declineFont = 14;
  static const double acceptFont = 15;
  static List<BoxShadow> get noteShadow => DS.shadows(const [BoxShadow(color: Color(0x1F000000), offset: Offset(0, 3), blurRadius: 10)]);
  static List<BoxShadow> get barShadow => DS.shadows(const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 10), blurRadius: 26)]);
}
