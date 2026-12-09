import 'package:flutter/material.dart';

import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../buddy/buddy_error_types.dart';
import '../../friends/models/friend_models.dart';
import '../../social/shared/social_nav.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import 'person_row.dart';
import 'remove_member_dialog.dart';
import 'requests_strings.dart';

/// Frame C2: group header row, MEMBERS, the owner marked Admin; the owner sees Remove on each member (remove = ban).
/// Built from `travellers_owner_screen.dart` (rows, remove) as a sheet; paging is the server keyset of 30.
class OutingMembersSheet extends StatefulWidget {
  const OutingMembersSheet({super.key, required this.tripId, this.outing, this.repo, this.confirmRemove});

  final String tripId;
  final Outing? outing;
  final OutingRepository? repo;

  /// Tests replace the confirm dialog.
  final Future<bool> Function(BuildContext context, MemberRow member)? confirmRemove;

  static const Key sheetKey = ValueKey('outing_members_sheet');
  static Key rowKey(String id) => ValueKey('member_row_$id');
  static Key removeKey(String id) => ValueKey('member_remove_$id');

  static Future<void> show(BuildContext context, String tripId, {Outing? outing, OutingRepository? repo}) =>
      Sheet3D.show<void>(context, builder: (_) => OutingMembersSheet(tripId: tripId, outing: outing, repo: repo));

  /// "Dec 6" for a dated plan or event, "Within 2 months" for a rough plan.
  static String dateLine(OutingWhen w) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    String day(DateTime d) => '${months[d.month - 1]} ${d.day}';
    return switch (w) {
      OutingExact(:final start) => day(start),
      OutingAt(:final eventAt) => day(eventAt.toLocal()),
      OutingRough(:final months) => OutingStrings.withinMonths(months),
    };
  }

  static String initialsOf(String title) {
    final words = title.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '';
    final a = words.first.substring(0, 1);
    final b = words.length > 1 ? words[1].substring(0, 1) : '';
    return (a + b).toUpperCase();
  }

  @override
  State<OutingMembersSheet> createState() => _OutingMembersSheetState();
}

enum _Load { loading, ready, failed, offline, gone }

class _OutingMembersSheetState extends State<OutingMembersSheet> {
  late final OutingRepository _repo = widget.repo ?? OutingRepository.instance;
  final _scroll = ScrollController();
  final List<MemberRow> _rows = [];
  final Set<String> _removing = {};
  Outing? _outing;
  String? _cursor;
  bool _loadingMore = false;
  _Load _load = _Load.loading;

  @override
  void initState() {
    super.initState();
    _outing = widget.outing;
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - DS.s(200)) _more();
    });
    _start();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_outing == null) {
      final cached = await _repo.cachedPage(widget.tripId);
      if (!mounted) return;
      if (cached != null) setState(() => _outing = cached.card);
    }
    await _reload();
    if (_outing == null && mounted) {
      final r = await _repo.page(widget.tripId);
      if (r case OutingOk<OutingPage>(:final value) when mounted) setState(() => _outing = value.card);
    }
  }

  Future<void> _reload() async {
    final r = await _repo.members(widget.tripId, force: true);
    if (!mounted) return;
    setState(() {
      switch (r) {
        case OutingOk<OutingPageOf<MemberRow>>(:final value):
          _rows
            ..clear()
            ..addAll(value.items);
          _cursor = value.nextCursor;
          _load = _Load.ready;
        case OutingErr<OutingPageOf<MemberRow>>(:final failure):
          if (_rows.isNotEmpty) {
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
    _loadingMore = true;
    final r = await _repo.members(widget.tripId, cursor: c);
    _loadingMore = false;
    if (!mounted) return;
    if (r case OutingOk<OutingPageOf<MemberRow>>(:final value)) {
      setState(() {
        final known = _rows.map((m) => m.userId).toSet();
        _rows.addAll(value.items.where((m) => m.userId == null || !known.contains(m.userId)));
        _cursor = value.nextCursor;
      });
    }
  }

  OutingKind get _kind => _outing?.kind ?? OutingKind.plan;

  bool get _iAmOwner => _outing?.isOwner ?? _rows.any((m) => m.isAdmin && m.friend.state == FriendStateKind.self);

  Future<void> _remove(MemberRow m) async {
    final id = m.userId;
    if (id == null || _removing.contains(id)) return;
    final ok = await (widget.confirmRemove?.call(context, m) ??
        RemoveMemberDialog.ask(context, tripId: widget.tripId, userId: id, name: m.name, kind: _kind));
    if (!ok || !mounted) return;
    setState(() => _removing.add(id));
    final r = await _repo.removeMember(widget.tripId, id);
    if (!mounted) return;
    switch (r) {
      case OutingOk<void>():
        setState(() {
          _rows.removeWhere((x) => x.userId == id);
          _removing.remove(id);
        });
        AppToast.success(RequestsStrings.removed);
      case OutingErr<void>(:final failure):
        setState(() => _removing.remove(id));
        final line = failure is OutingOffline && !failure.slow
            ? OutingStrings.offlineAction
            : ErrorMessages.messageFor(failure, action: ErrorAction.removeMember, kind: _kind, fallback: OutingStrings.failed);
        if (line != null) AppToast.error(line);
        if (failure is OutingNotFound || failure.type == BuddyErrorTypes.notOnTrip) await _reload();
    }
  }

  Widget _header() {
    final o = _outing;
    final title = o?.title ?? '';
    final n = o?.goingCount ?? _rows.length;
    final tone = OutingLook.tone(_kind);
    return Container(
      padding: DS.sym(h: 14, v: 12),
      decoration: BoxDecoration(color: MembersLook.headFill, borderRadius: DS.circular(18)),
      child: Row(
        children: [
          Container(
            width: DS.s(54),
            height: DS.s(54),
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: tone.gradient, borderRadius: DS.circular(15)),
            child: Text(OutingMembersSheet.initialsOf(title), maxLines: 1, textScaler: TextScaler.noScaling, style: Ink3D.text(15, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
          ),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                if (o != null)
                  Text(OutingStrings.membersLine(n, OutingMembersSheet.dateLine(o.when), o.placeName ?? o.cityLine),
                      maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(MemberRow m) {
    final me = m.friend.state == FriendStateKind.self;
    final id = m.userId;
    final removing = id != null && _removing.contains(id);
    final canRemove = _iAmOwner && !m.isAdmin && !me && id != null;
    final sub = me ? OutingStrings.you : (m.homeCity ?? '');
    final opens = id != null && !me;
    return AnimatedOpacity(
      key: OutingMembersSheet.rowKey(id ?? 'hidden_${m.name}_${m.initial}'),
      opacity: removing ? 0.45 : 1,
      duration: const Duration(milliseconds: 150),
      child: Padding(
        padding: DS.gapInsets(b: 10),
        child: OutingPersonRow(
          look: opens ? PersonRowLook.card : PersonRowLook.flat,
          initial: m.initial,
          seed: id ?? m.name,
          photoUrl: m.photoUrl,
          title: PersonLines.title(m.name),
          verified: m.verified,
          sub: sub,
          onTap: opens ? () => SocialNav.openTraveller(id) : null,
          trailing: m.isAdmin
              ? Text(OutingStrings.admin, maxLines: 1, style: Ink3D.text(12.5, FontWeight.w700, Ink3D.grey, letterSpacing: 0))
              : canRemove
                  ? OutingRowPill(key: OutingMembersSheet.removeKey(id), label: OutingStrings.remove, kind: RowPillKind.dangerText, busy: removing, onTap: () => _remove(m))
                  : null,
        ),
      ),
    );
  }

  Widget _list() {
    switch (_load) {
      case _Load.loading:
        return ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: DS.insets(l: 20, r: 20),
          children: [for (var i = 0; i < 3; i++) Padding(padding: DS.gapInsets(b: 10), child: SkeletonBox(height: DS.s(68), borderRadius: DS.circular(18)))],
        );
      case _Load.gone:
        return Center(child: StateCard(title: OutingStrings.notAvailableTitle(_kind), message: OutingStrings.notAvailableLine, asset: ListingArt.luggage));
      case _Load.offline:
      case _Load.failed:
        return Center(
          child: StateCard.error(title: _load == _Load.offline ? OutingStrings.offlineAction : OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: _reload),
        );
      case _Load.ready:
        return ListView.builder(
          controller: _scroll,
          padding: DS.insets(l: 20, r: 20),
          itemCount: _rows.length,
          itemBuilder: (_, i) => _row(_rows[i]),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Sheet3D(
      key: OutingMembersSheet.sheetKey,
      tone: OutingLook.tone(_kind),
      size: SheetSize.list,
      showClose: false,
      scrollable: false,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: Container(width: DS.s(46), height: DS.s(5), decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(3)))),
          Gap.v(14),
          Padding(padding: DS.insets(l: 20, r: 20), child: _header()),
          Gap.v(12),
          Padding(
            padding: DS.insets(l: 24, t: 4, r: 24, b: 8),
            child: Semantics(
              header: true,
              child: Text(OutingStrings.membersCaps, style: Ink3D.text(12, FontWeight.w700, MembersLook.capsInk, letterSpacing: 0.7)),
            ),
          ),
          Expanded(child: _list()),
        ],
      ),
    );
  }
}

abstract final class MembersLook {
  static const Color headFill = Color(0xFFF3F5FC);
  static const Color capsInk = Color(0xFF6B7A80);
}
