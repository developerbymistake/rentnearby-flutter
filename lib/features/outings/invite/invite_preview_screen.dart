import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../config/app_frame.dart';
import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../services/notification_service.dart';
import '../../../utils/app_toast.dart';
import '../../social/shared/social_me_controller.dart';
import '../data/outing_errors.dart';
import '../data/outing_join_repository.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_route_names.dart';
import '../outing_strings.dart';
import '../page/sections/outing_cover.dart';
import '../page/sections/outing_facts_card.dart';
import '../page/states/outing_page_states.dart';
import '../requests/outing_limit_prompt.dart';
import '../requests/requests_strings.dart';

/// Frame V3: what a person sees after opening an invite link, drawn as the plan page (cover, creator photo, facts) with one
/// button. Opening NEVER redeems (R-S9): only the button press posts the code with a `clientRequestId` (Join on an open
/// outing, Send request on a gender-limited one). The code is kept in memory only; it is never shown, logged or put in a
/// toast. A used-up, rotated or wrong code is the X1 screen.
class InvitePreviewScreen extends StatefulWidget {
  const InvitePreviewScreen({super.key, required this.code, this.repo});

  final String code;
  final OutingJoinRepository? repo;

  static const Key buttonKey = ValueKey('invite_preview_button');
  static const Key notAvailableKey = ValueKey('invite_preview_not_available');
  static const Key scrollKey = ValueKey('invite_preview_scroll');

  static Widget fromRoute() {
    final c = OutingNav.args()[OutingRouteArgs.code];
    return InvitePreviewScreen(code: c is String ? c : '');
  }

  @override
  State<InvitePreviewScreen> createState() => _InvitePreviewScreenState();
}

enum _View { loading, ready, gone, offline, failed }

class _InvitePreviewScreenState extends State<InvitePreviewScreen> {
  late final OutingJoinRepository _repo = widget.repo ?? OutingJoinRepository.instance;
  final String _clientRequestId = const Uuid().v4();
  InvitePreview? _preview;
  _View _view = _View.loading;
  OutingFailure? _loadFailure;
  bool _busy = false;
  bool _requested = false;
  final _scroll = ScrollController();
  final _solid = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    if (widget.code.isEmpty) {
      _view = _View.gone;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _solid.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_view != _View.loading) setState(() => _view = _View.loading);
    final r = await _repo.preview(widget.code);
    if (!mounted) return;
    setState(() {
      switch (r) {
        case OutingOk<InvitePreview>(:final value):
          _preview = value;
          _view = _View.ready;
        case OutingErr<InvitePreview>(:final failure):
          _loadFailure = failure;
          _view = failure is OutingNotFound ? _View.gone : (failure is OutingOffline ? _View.offline : _View.failed);
      }
    });
  }

  Future<void> _redeem() async {
    final p = _preview;
    if (_busy || p == null) return;
    setState(() => _busy = true);
    final r = await _repo.redeem(widget.code, clientRequestId: _clientRequestId);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case OutingOk<JoinResult>(:final value):
        NotificationService.askAtGoodMoment();
        SocialMeController.maybe?.invalidate();
        if (value.joined) {
          AppToast.success(OutingStrings.youJoined(p.outing.kind));
          OutingNav.replaceWithPage(value.tripId);
        } else {
          AppToast.success(OutingStrings.requestSent);
          setState(() => _requested = true);
        }
      case OutingErr<JoinResult>(:final failure):
        if (await OutingLimitPrompt.show(context, failure, kind: p.outing.kind)) return;
        switch (failure) {
          case OutingNotFound():
            setState(() => _view = _View.gone);
          case OutingUseJoinRequest(:final tripId):
            OutingNav.replaceWithPage(tripId);
          case OutingOffline(slow: false):
            AppToast.error(OutingStrings.offlineAction);
          case OutingOnHold() || OutingRateLimited():
            ErrorMessages.show(failure, kind: p.outing.kind);
          default:
            ErrorMessages.show(failure, kind: p.outing.kind, fallback: OutingStrings.couldNotSend);
            await _load();
        }
    }
  }

  void _back() => Navigator.of(context).maybePop();

  String get _failedLine {
    final f = _loadFailure;
    return (f == null ? null : ErrorMessages.messageFor(f, fallback: OutingStrings.failed)) ?? OutingStrings.failed;
  }

  void _onScroll() {
    final edge = OutingLook.coverHeight(context) - DS.s(OutingLook.topBar);
    final o = _scroll.offset;
    if (!_solid.value && o > edge + DS.s(8)) _solid.value = true;
    if (_solid.value && o < edge - DS.s(8)) _solid.value = false;
  }

  Widget _header(InvitePreview p, double cover) {
    final o = p.outing;
    final about = (p.about ?? '').trim();
    return Stack(
        clipBehavior: Clip.none,
        children: [
          OutingCover(kind: o.kind, height: cover, cityKey: o.city.key, photoUrl: o.spotPhotoUrl),
          Container(
            margin: EdgeInsets.only(top: cover - DS.s(28)),
            padding: DS.insets(l: 18, t: 26, r: 18),
            decoration: BoxDecoration(
              color: DesignColors.brandTint,
              borderRadius: DS.br(BorderRadius.vertical(top: Radius.circular(OutingLook.sheetRadius))),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: DS.gapInsets(l: 4, t: 6, r: 4, b: 14),
                  child: Semantics(header: true, child: Text(o.title, style: Ink3D.text(26, FontWeight.w700, Ink3D.title, height: 1.15, letterSpacing: 0))),
                ),
                OutingFactsCard(page: OutingPage(card: o, viewer: const OutingViewer(role: OutingViewerRole.visitor), version: 0)),
                OutingDetailsCard(text: about),
              ],
            ),
          ),
          Positioned(left: DS.s(20), top: cover - DS.s(100), child: CreatorBadge(owner: o.owner)),
        ],
      );
  }

  Widget _button(InvitePreview p) {
    final o = p.outing;
    final tone = OutingLook.tone(o.kind);
    if (o.myState == OutingMyState.member || o.myState == OutingMyState.owner) {
      return GradientPillButton(key: InvitePreviewScreen.buttonKey, tone: tone, label: RequestsStrings.openItem, height: OutingLook.fab, onTap: () => OutingNav.replaceWithPage(o.tripId));
    }
    final pending = _requested || o.myState == OutingMyState.requested || p.reason == 'requested';
    final open = p.canRedeem && !pending;
    final label = pending ? OutingStrings.requestPending : (p.redeemMode == RedeemMode.request ? OutingStrings.sendRequest : OutingStrings.joinItem(o.kind));
    final note = pending ? OutingStrings.ownerWillAnswer : (p.canRedeem ? null : RequestsStrings.cannotJoinReason(p.reason, o.kind, o.joinGender));
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null) ...[
          Text(note, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w600, Ink3D.grey, letterSpacing: 0)),
          Gap.v(8),
        ],
        GradientPillButton(
          key: InvitePreviewScreen.buttonKey,
          tone: tone,
          label: open ? label : (pending ? label : OutingStrings.cannotJoin),
          height: OutingLook.fab,
          enabled: open,
          loading: _busy,
          onTap: open ? _redeem : null,
          offColor: DesignColors.progressTrack,
          offLabelColor: Form3D.todoText,
        ),
      ],
    );
  }

  Widget _page(InvitePreview p, double cover) => Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                CustomScrollView(
                  key: InvitePreviewScreen.scrollKey,
                  controller: _scroll,
                  slivers: [
                    SliverToBoxAdapter(child: _header(p, cover)),
                    SliverToBoxAdapter(child: SizedBox(height: DS.s(16))),
                  ],
                ),
                Positioned(left: 0, right: 0, top: 0, child: OutingTopBar(solid: _solid, actions: (_) => const [], onBack: _back)),
              ],
            ),
          ),
          PinnedBar(dock: false, children: [_button(p)]),
        ],
      );

  Widget _body(BuildContext context) {
    final cover = OutingLook.coverHeight(context);
    final kind = _preview?.outing.kind ?? OutingKind.plan;
    switch (_view) {
      case _View.loading:
        return Stack(children: [
          OutingPageSkeleton(coverHeight: cover),
          Positioned(left: 0, right: 0, top: 0, child: OutingTopBar(solid: _solid, actions: (_) => const [], onBack: _back)),
        ]);
      case _View.gone:
        return SafeArea(
          bottom: false,
          child: KeyedSubtree(key: InvitePreviewScreen.notAvailableKey, child: OutingNotAvailable(kind: kind, removed: false, onBack: _back)),
        );
      case _View.offline:
      case _View.failed:
        return SafeArea(
          child: Column(
            children: [
              FlowHeader(tone: OutingLook.tone(kind), title: '', onBack: _back),
              Expanded(
                child: Center(
                  child: StateCard.error(title: _view == _View.offline ? OutingStrings.offlineAction : _failedLine, actionLabel: OutingStrings.retry, onAction: _load),
                ),
              ),
            ],
          ),
        );
      case _View.ready:
        return _page(_preview!, cover);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DesignColors.brandTint,
        resizeToAvoidBottomInset: false,
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth), child: _body(context)),
        ),
      );
}
