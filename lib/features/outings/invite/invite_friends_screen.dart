import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/input_formatters.dart';
import '../../friends/friends_strings.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_route_names.dart';
import '../outing_strings.dart';
import '../requests/person_row.dart';
import '../requests/requests_strings.dart';
import 'invite_link_sheet.dart';

/// Frames V1 / V1b: pick friends to invite (the source is the owner's friends, `invite-candidates`). Moved from
/// `buddy/sharing/screens/invite_people_screen.dart`: the same picker, paging, one `clientRequestId` per screen kept across
/// retries, and the seat refusal; no "Find travellers" button (RC-12).
class InviteFriendsScreen extends StatefulWidget {
  const InviteFriendsScreen({super.key, required this.tripId, this.kind = OutingKind.plan, this.repo});

  final String tripId;
  final OutingKind kind;
  final OutingRepository? repo;

  static const Key searchKey = ValueKey('invite_search');
  static const Key sendKey = ValueKey('invite_send');
  static const Key emptyKey = ValueKey('invite_empty');
  static const Key noResultKey = ValueKey('invite_no_result');
  static const Key shareLinkKey = ValueKey('invite_share_link');
  static Key rowKey(String id) => ValueKey('invite_row_$id');

  static Widget fromRoute() {
    final a = OutingNav.args();
    return InviteFriendsScreen(tripId: OutingNav.tripIdOf(a) ?? '', kind: OutingKind.parse(a[OutingRouteArgs.kind]));
  }

  @override
  State<InviteFriendsScreen> createState() => _InviteFriendsScreenState();
}

enum _Load { loading, ready, failed, offline, gone }

class _InviteFriendsScreenState extends State<InviteFriendsScreen> {
  late final OutingRepository _repo = widget.repo ?? OutingRepository.instance;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _debounce = FlowDebounce();
  String _clientRequestId = const Uuid().v4();
  final List<InviteCandidate> _items = [];
  final List<String> _ticked = [];
  String? _cursor;
  String _query = '';
  bool _loadingMore = false;
  bool _sending = false;
  bool _everHadFriends = false;
  bool _loaded = false;
  _Load _load = _Load.loading;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - DS.s(200)) _more();
    });
    _reload();
  }

  @override
  void dispose() {
    _debounce.dispose();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final gen = ++_gen;
    if (!_loaded) setState(() => _load = _Load.loading);
    final r = await _repo.inviteCandidates(widget.tripId, q: _query, force: true);
    if (!mounted || gen != _gen) return;
    setState(() {
      switch (r) {
        case OutingOk<OutingPageOf<InviteCandidate>>(:final value):
          _items
            ..clear()
            ..addAll(value.items);
          _cursor = value.nextCursor;
          if (_query.isEmpty) _everHadFriends = _items.isNotEmpty;
          _ticked.removeWhere((id) => !_items.any((c) => c.person.userId == id && c.canInvite));
          _loaded = true;
          _load = _Load.ready;
        case OutingErr<OutingPageOf<InviteCandidate>>(:final failure):
          if (_loaded) {
            AppToast.error(failure is OutingOffline ? OutingStrings.offlineAction : OutingStrings.failed);
          } else {
            _load = failure is OutingNotFound ? _Load.gone : (failure is OutingOffline ? _Load.offline : _Load.failed);
          }
      }
    });
  }

  Future<void> _more() async {
    final c = _cursor;
    if (c == null || _loadingMore) return;
    final gen = _gen;
    _loadingMore = true;
    final r = await _repo.inviteCandidates(widget.tripId, q: _query, cursor: c);
    _loadingMore = false;
    if (!mounted || gen != _gen) return;
    if (r case OutingOk<OutingPageOf<InviteCandidate>>(:final value)) {
      setState(() {
        final known = _items.map((i) => i.person.userId).toSet();
        _items.addAll(value.items.where((i) => !known.contains(i.person.userId)));
        _cursor = value.nextCursor;
      });
    }
  }

  void _onSearch(String text) {
    _debounce(() {
      final q = text.trim();
      if (q == _query) return;
      _query = q;
      _cursor = null;
      _reload();
    });
  }

  void _tap(InviteCandidate c) {
    if (!c.canInvite) return;
    setState(() => _ticked.contains(c.person.userId) ? _ticked.remove(c.person.userId) : _ticked.add(c.person.userId));
  }

  String _nameOf(String id) => _items.where((i) => i.person.userId == id).map((i) => i.person.firstName).firstOrNull ?? '';

  Future<void> _send() async {
    if (_sending || _ticked.isEmpty) return;
    await FlowKeyboard.closeAndSettle(context);
    if (!mounted) return;
    setState(() => _sending = true);
    final ids = List<String>.of(_ticked);
    final r = await _repo.invite(widget.tripId, ids, clientRequestId: _clientRequestId);
    if (!mounted) return;
    setState(() => _sending = false);
    switch (r) {
      case OutingOk<void>():
        _clientRequestId = const Uuid().v4();
        AppToast.success(ids.length == 1 ? RequestsStrings.inviteSentTo(_nameOf(ids.first)) : RequestsStrings.invitesSent(ids.length));
        await Navigator.of(context).maybePop();
      case OutingErr<void>(:final failure):
        AppToast.error(switch (failure) {
          OutingJoinNotOpen(:final type) when type == OutingErrorTypes.tripFull => OutingStrings.noSeatsLeft(widget.kind),
          OutingRateLimited() => RequestsStrings.inviteLimit,
          OutingReadOnlyFailure() => OutingStrings.readOnly(widget.kind),
          OutingOffline() => OutingStrings.offlineAction,
          _ => OutingStrings.failed,
        });
        if (failure is! OutingOffline && failure is! OutingRateLimited) {
          _ticked.clear();
          await _reload();
        }
    }
  }

  Future<void> _shareLink() async {
    await FlowKeyboard.closeAndSettle(context);
    if (!mounted) return;
    await InviteLinkSheet.show(context, widget.tripId, kind: widget.kind);
  }

  String? _stateLabel(InviteCandidate c) => switch (c.state) {
        InviteCandidateState.invited => OutingStrings.invited,
        InviteCandidateState.member => OutingStrings.joined,
        InviteCandidateState.requested => RequestsStrings.requestPendingShort,
        InviteCandidateState.cannot => c.reason == 'removed' ? OutingStrings.removed : OutingStrings.cannotJoin,
        InviteCandidateState.none => null,
      };

  Widget _check(bool on) {
    final tone = OutingLook.tone(widget.kind);
    return ExcludeSemantics(
      child: Container(
        width: DS.s(26),
        height: DS.s(26),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: on ? tone.gradient : null,
          border: on ? null : Border.all(color: InviteLook.checkRing, width: DS.s(2)),
        ),
        child: on ? Icon(Icons.check_rounded, size: DS.s(16), color: DesignColors.onPrimary) : null,
      ),
    );
  }

  Widget _row(InviteCandidate c) {
    final p = c.person;
    final on = _ticked.contains(p.userId);
    final state = _stateLabel(c);
    return Padding(
      key: InviteFriendsScreen.rowKey(p.userId),
      padding: DS.gapInsets(l: 20, r: 20, b: 10),
      child: Semantics(
        checked: c.canInvite ? on : null,
        enabled: c.canInvite,
        child: Opacity(
          opacity: c.canInvite ? 1 : 0.6,
          child: OutingPersonRow(
            look: PersonRowLook.card,
            initial: p.initial,
            seed: p.userId,
            photoUrl: p.photoUrl,
            title: PersonLines.title(p.name, p.age),
            sub: p.homeCity,
            onTap: c.canInvite ? () => _tap(c) : null,
            trailing: state == null ? _check(on) : OutingRowChip(label: state),
          ),
        ),
      ),
    );
  }

  Widget _searchBox() => Container(
        key: InviteFriendsScreen.searchKey,
        margin: DS.insets(l: 20, t: 12, r: 20, b: 12),
        constraints: BoxConstraints(minHeight: DS.s(48)),
        padding: DS.sym(h: 18),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: InviteLook.searchShadow),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: DS.s(20), color: Ink3D.hint),
            Gap.h(8),
            Expanded(
              child: TextField(
                controller: _search,
                onChanged: _onSearch,
                textInputAction: TextInputAction.search,
                inputFormatters: noEmojiInputFormatters,
                style: Ink3D.text(15, FontWeight.w400, Ink3D.body, letterSpacing: 0),
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  contentPadding: DS.sym(v: 12),
                  hintText: OutingStrings.searchFriends,
                  hintStyle: Ink3D.text(15, FontWeight.w400, Ink3D.hint, letterSpacing: 0),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _empty() => Center(
        key: InviteFriendsScreen.emptyKey,
        child: SingleChildScrollView(
          padding: DS.insets(l: 30, t: 26, r: 30, b: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ExcludeSemantics(child: Art3D(asset: InviteLook.friendsArt, size: 118, shadowBlur: 6, shadowOffset: Offset(5, 8), shadowAlpha: 0.22)),
              Gap.v(10),
              Text(OutingStrings.noFriendsTitle, textAlign: TextAlign.center, style: Ink3D.text(20, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              Gap.v(6),
              Text(OutingStrings.noFriendsLine, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, InviteLook.sub, height: 1.5, letterSpacing: 0)),
            ],
          ),
        ),
      );

  bool get _noFriends => _load == _Load.ready && !_everHadFriends && _query.isEmpty && _items.isEmpty;

  Widget _withSearch(Widget list) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_searchBox(), Expanded(child: list)],
      );

  Widget _list() {
    if (_items.isEmpty) {
      return Center(
        key: InviteFriendsScreen.noResultKey,
        child: SingleChildScrollView(
          padding: DS.insets(l: 20, t: 20, r: 20, b: 20),
          child: StateCard(title: FriendsStrings.noFriendFound, message: FriendsStrings.noFriendFoundLine, asset: ListingArt.panda),
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: DS.gapInsets(b: 12),
      itemCount: _items.length,
      itemBuilder: (_, i) => _row(_items[i]),
    );
  }

  Widget _body() {
    switch (_load) {
      case _Load.loading:
        return _withSearch(ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: DS.insets(l: 20, t: 0, r: 20),
          children: [for (var i = 0; i < 4; i++) Padding(padding: DS.gapInsets(b: 10), child: SkeletonBox(height: DS.s(74), borderRadius: DS.circular(20)))],
        ));
      case _Load.gone:
        return Center(child: StateCard(title: OutingStrings.notAvailableTitle(widget.kind), message: OutingStrings.notAvailableLine, asset: ListingArt.luggage));
      case _Load.offline:
      case _Load.failed:
        return _withSearch(Center(child: StateCard.error(title: _load == _Load.offline ? OutingStrings.offlineAction : OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: _reload)));
      case _Load.ready:
        if (_noFriends) return _empty();
        return _withSearch(_list());
    }
  }

  Widget _footer() {
    final tone = OutingLook.tone(widget.kind);
    final Widget button = _noFriends
        ? GradientPillButton(key: InviteFriendsScreen.shareLinkKey, tone: tone, label: OutingStrings.shareInviteLink, height: InviteLook.ctaHeight, fontSize: InviteLook.ctaFont, onTap: _shareLink)
        : GradientPillButton(
            key: InviteFriendsScreen.sendKey,
            tone: tone,
            label: _ticked.isEmpty ? OutingStrings.inviteFriends : OutingStrings.inviteN(_ticked.length),
            height: InviteLook.ctaHeight,
            fontSize: InviteLook.ctaFont,
            enabled: _ticked.isNotEmpty,
            loading: _sending,
            onTap: _ticked.isEmpty || _sending ? null : _send,
            offColor: InviteLook.ctaOff,
            offLabelColor: InviteLook.ctaOffInk,
          );
    return Padding(padding: DS.insets(l: 20, t: 12, r: 20, b: 22), child: button);
  }

  @override
  Widget build(BuildContext context) => CreateFlowScaffold(
        tone: OutingLook.tone(widget.kind),
        title: OutingStrings.inviteFriends,
        body: _body(),
        footer: _load == _Load.ready ? _footer() : const SizedBox.shrink(),
      );
}

abstract final class InviteLook {
  static const String friendsArt = 'assets/images/design/hub/buddies.png';
  static const Color checkRing = Color(0xFFB9BED8);
  static const Color sub = Color(0xFF5E6E75);
  static const Color ctaOff = Color(0xFFD9DBE6);
  static const Color ctaOffInk = Color(0xFF8C90A5);
  static const double ctaHeight = 60;
  static const double ctaFont = 17;
  static List<BoxShadow> get searchShadow => DS.shadows(const [BoxShadow(color: Color(0x1A000000), offset: Offset(0, 3), blurRadius: 10)]);
}
