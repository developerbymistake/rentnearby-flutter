import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../requests/requests_strings.dart';

/// Frame V2: the server's invite link (never composed here), how long it works and how many can still use it; Copy link,
/// Share and Make a new link. Shown text = `InviteLink.display` (host + 6 code characters); copy and share use the full url.
class InviteLinkSheet extends StatefulWidget {
  const InviteLinkSheet({super.key, required this.tripId, this.kind = OutingKind.plan, this.seats, this.genderLimited = false, this.repo, this.share});

  final String tripId;
  final OutingKind kind;

  /// Use cap of a link (= seats); unknown until the page is known.
  final int? seats;
  final bool genderLimited;
  final OutingRepository? repo;
  final Future<void> Function(String text)? share;

  static const Key sheetKey = ValueKey('invite_link_sheet');
  static const Key linkKey = ValueKey('invite_link_text');
  static const Key copyKey = ValueKey('invite_link_copy');
  static const Key shareKey = ValueKey('invite_link_share');
  static const Key newLinkKey = ValueKey('invite_link_new');

  static Future<void> show(BuildContext context, String tripId, {OutingKind kind = OutingKind.plan, int? seats, bool genderLimited = false, OutingRepository? repo}) =>
      Sheet3D.show<void>(context, builder: (_) => InviteLinkSheet(tripId: tripId, kind: kind, seats: seats, genderLimited: genderLimited, repo: repo));

  @override
  State<InviteLinkSheet> createState() => _InviteLinkSheetState();
}

class _InviteLinkSheetState extends State<InviteLinkSheet> {
  late final OutingRepository _repo = widget.repo ?? OutingRepository.instance;
  InviteLink? _link;
  OutingFailure? _failure;
  bool _busy = true;
  int? _seats;
  bool _genderLimited = false;

  @override
  void initState() {
    super.initState();
    _seats = widget.seats;
    _genderLimited = widget.genderLimited;
    _load();
  }

  Future<void> _load() async {
    if (_seats == null) {
      final page = await _repo.cachedPage(widget.tripId);
      if (page != null) {
        _seats = page.card.seats;
        _genderLimited = page.card.joinGender != JoinGender.anyone;
      }
    }
    if (!mounted) return;
    if (!_busy || _failure != null) {
      setState(() {
        _busy = true;
        _failure = null;
      });
    }
    final r = await _repo.inviteLink(widget.tripId);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (r) {
        case OutingOk<InviteLink>(:final value):
          _link = value;
        case OutingErr<InviteLink>(:final failure):
          _failure = failure;
      }
    });
  }

  Future<void> _copy() async {
    final l = _link;
    if (l == null) return;
    await Clipboard.setData(ClipboardData(text: l.url));
    AppToast.success(OutingStrings.linkCopied);
  }

  Future<void> _share() async {
    final l = _link;
    if (l == null) return;
    final text = OutingStrings.shareInvite(widget.kind, l.url);
    final custom = widget.share;
    if (custom != null) {
      await custom(text);
    } else {
      await SharePlus.instance.share(ShareParams(text: text));
    }
  }

  Future<void> _rotate() async {
    final ok = await Dialog3D.show<bool>(
      context,
      builder: (c) => Dialog3D(
        tone: OutingLook.tone(widget.kind),
        title: OutingStrings.newLinkTitle,
        body: OutingStrings.newLinkLine,
        primaryLabel: OutingStrings.makeNewLinkCta,
        primaryKey: const ValueKey('invite_link_new_confirm'),
        onPrimary: () => Navigator.of(c).pop(true),
        secondaryLabel: OutingStrings.cancel,
        onSecondary: () => Navigator.of(c).pop(false),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final r = await _repo.rotateInviteLink(widget.tripId);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case OutingOk<InviteLink>(:final value):
        setState(() => _link = value);
      case OutingErr<InviteLink>(:final failure):
        AppToast.error(failure is OutingOffline ? OutingStrings.offlineAction : OutingStrings.failed);
    }
  }

  int _daysLeft(InviteLink l) {
    final at = l.expiresAt;
    if (at == null) return 0;
    final now = SocialMeController.maybe?.serverNow() ?? DateTime.now().toUtc();
    final h = at.difference(now).inHours;
    return h <= 0 ? 0 : (h / 24).ceil();
  }

  Widget _tile(String label, String value, Key key) => Expanded(
        child: Container(
          key: key,
          padding: DS.sym(h: 14, v: 10),
          decoration: BoxDecoration(color: InviteLinkLook.tileFill, borderRadius: DS.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(11, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            ],
          ),
        ),
      );

  Widget _linkBox(String text) => Container(
        constraints: BoxConstraints(minHeight: DS.s(54)),
        padding: DS.sym(h: 16, v: 10),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(18), border: Border.all(color: InviteLinkLook.border, width: DS.s(2))),
        child: Row(
          children: [
            Icon(Icons.link_rounded, size: DS.s(20), color: OutingLook.tone(widget.kind).g2),
            Gap.h(12),
            Expanded(
              child: Text(text, key: InviteLinkSheet.linkKey, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: Ink3D.text(14, FontWeight.w500, Ink3D.title, letterSpacing: 0)),
            ),
          ],
        ),
      );

  Widget _content() {
    final tone = OutingLook.tone(widget.kind);
    final l = _link;
    if (l == null) {
      if (_busy) {
        return Padding(
          padding: DS.sym(v: 20),
          child: Text(RequestsStrings.gettingLink, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
        );
      }
      final f = _failure;
      return StateCard.error(title: f is OutingOffline ? OutingStrings.offlineAction : OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: _load);
    }
    final seats = _seats ?? l.usesLeft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _linkBox(l.display),
        Gap.v(12),
        Row(
          children: [
            _tile(RequestsStrings.expiresIn, RequestsStrings.days(_daysLeft(l)), const ValueKey('invite_link_expiry')),
            Gap.h(10),
            _tile(RequestsStrings.usesLeftLabel, RequestsStrings.usesOf(l.usesLeft, seats < l.usesLeft ? l.usesLeft : seats), const ValueKey('invite_link_uses')),
          ],
        ),
        Gap.v(12),
        FitOrWrapRow(
          spacing: 10,
          minChildWidth: 110,
          children: [
            WhitePillButton(key: InviteLinkSheet.copyKey, tone: tone, label: OutingStrings.copyLink, height: InviteLinkLook.pillHeight, fontSize: InviteLinkLook.copyFont, onTap: _busy ? null : _copy),
            GradientPillButton(key: InviteLinkSheet.shareKey, tone: tone, label: OutingStrings.share, height: InviteLinkLook.pillHeight, fontSize: InviteLinkLook.shareFont, onTap: _busy ? null : _share),
          ],
        ),
        Gap.v(12),
        Center(
          child: Tap3D(
            tapKey: InviteLinkSheet.newLinkKey,
            onTap: _busy ? null : _rotate,
            label: OutingStrings.makeNewLink,
            exclude: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: DS.s(44)),
              child: Center(
                widthFactor: 1,
                child: Text(OutingStrings.makeNewLink, style: Ink3D.text(14, FontWeight.w700, tone.text, letterSpacing: 0)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Sheet3D(
      key: InviteLinkSheet.sheetKey,
      tone: OutingLook.tone(widget.kind),
      showClose: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(child: Container(width: DS.s(46), height: DS.s(5), decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(3)))),
          Gap.v(14),
          Semantics(header: true, child: Text(OutingStrings.inviteLink, style: Ink3D.text(21, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
          Gap.v(4),
          Text(_genderLimited ? OutingStrings.linkAnyoneAsk(widget.kind) : OutingStrings.linkAnyoneJoin(widget.kind),
              style: Ink3D.text(13.5, FontWeight.w400, InviteLinkLook.sub, height: 1.45, letterSpacing: 0)),
          Gap.v(12),
          _content(),
        ],
      ),
    );
  }
}

abstract final class InviteLinkLook {
  static const Color tileFill = Color(0xFFF5F6FD);
  static const Color border = Color(0xFFD5D8E8);
  static const Color sub = Color(0xFF5E6E75);
  static const double pillHeight = 46;
  static const double copyFont = 14;
  static const double shareFont = 15;
}
