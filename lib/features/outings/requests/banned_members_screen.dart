import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../buddy/shared/buddy_format.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_route_names.dart';
import '../outing_strings.dart';
import 'person_row.dart';

/// Frame C3 (owner only): people removed from the outing, each with Unban (optimistic, rollback, one toast).
class BannedMembersScreen extends StatefulWidget {
  const BannedMembersScreen({super.key, required this.tripId, this.kind = OutingKind.plan, this.repo});

  final String tripId;
  final OutingKind kind;
  final OutingRepository? repo;

  static Key unbanKey(String id) => ValueKey('banned_unban_$id');
  static const Key emptyKey = ValueKey('banned_empty');

  static Widget fromRoute() {
    final a = OutingNav.args();
    return BannedMembersScreen(tripId: OutingNav.tripIdOf(a) ?? '', kind: OutingKind.parse(a[OutingRouteArgs.kind]));
  }

  @override
  State<BannedMembersScreen> createState() => _BannedMembersScreenState();
}

enum _Load { loading, ready, failed, offline, gone }

class _BannedMembersScreenState extends State<BannedMembersScreen> {
  late final OutingRepository _repo = widget.repo ?? OutingRepository.instance;
  final _scroll = ScrollController();
  final List<BannedMember> _rows = [];
  final Set<String> _busy = {};
  String? _cursor;
  bool _loadingMore = false;
  _Load _load = _Load.loading;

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
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (_rows.isEmpty) setState(() => _load = _Load.loading);
    final r = await _repo.banned(widget.tripId, force: true);
    if (!mounted) return;
    setState(() {
      switch (r) {
        case OutingOk<OutingPageOf<BannedMember>>(:final value):
          _rows
            ..clear()
            ..addAll(value.items);
          _cursor = value.nextCursor;
          _load = _Load.ready;
        case OutingErr<OutingPageOf<BannedMember>>(:final failure):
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
    final r = await _repo.banned(widget.tripId, cursor: c);
    _loadingMore = false;
    if (!mounted) return;
    if (r case OutingOk<OutingPageOf<BannedMember>>(:final value)) {
      setState(() {
        final known = _rows.map((b) => b.person.userId).toSet();
        _rows.addAll(value.items.where((b) => !known.contains(b.person.userId)));
        _cursor = value.nextCursor;
      });
    }
  }

  Future<void> _unban(BannedMember b) async {
    final id = b.person.userId;
    if (_busy.contains(id)) return;
    final at = _rows.indexOf(b);
    setState(() {
      _busy.add(id);
      _rows.remove(b);
    });
    final r = await _repo.unban(widget.tripId, id);
    if (!mounted) return;
    setState(() => _busy.remove(id));
    switch (r) {
      case OutingOk<void>():
        AppToast.success(OutingStrings.canAskAgain(b.person.firstName));
      case OutingErr<void>(:final failure):
        setState(() => _rows.insert(at.clamp(0, _rows.length), b));
        AppToast.error(failure is OutingOffline ? OutingStrings.offlineAction : OutingStrings.failed);
    }
  }

  Widget _row(BannedMember b) {
    final p = b.person;
    final at = b.removedAt;
    return Padding(
      padding: DS.insets(l: 14, r: 10),
      child: OutingPersonRow(
        look: PersonRowLook.plain,
        initial: p.initial,
        seed: p.userId,
        photoUrl: p.photoUrl,
        title: PersonLines.title(p.name, p.age),
        sub: at == null ? null : OutingStrings.removedOn(BuddyFormat.dayMonth(at.toLocal())),
        trailing: OutingRowPill(key: BannedMembersScreen.unbanKey(p.userId), label: OutingStrings.unban, kind: RowPillKind.outline, tone: OutingLook.tone(widget.kind), onTap: () => _unban(b)),
      ),
    );
  }

  Widget _body() {
    switch (_load) {
      case _Load.loading:
        return ListView(
          padding: DS.insets(l: 20, t: 14, r: 20),
          physics: const NeverScrollableScrollPhysics(),
          children: [for (var i = 0; i < 3; i++) Padding(padding: DS.gapInsets(b: 10), child: SkeletonBox(height: DS.s(66), borderRadius: DS.circular(20)))],
        );
      case _Load.gone:
        return Center(child: StateCard(title: OutingStrings.notAvailableTitle(widget.kind), message: OutingStrings.notAvailableLine, asset: ListingArt.luggage));
      case _Load.offline:
      case _Load.failed:
        return Center(child: StateCard.error(title: _load == _Load.offline ? OutingStrings.offlineAction : OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: _reload));
      case _Load.ready:
        if (_rows.isEmpty) {
          return Center(
            key: BannedMembersScreen.emptyKey,
            child: SingleChildScrollView(child: StateCard(title: OutingStrings.emptyBannedTitle, message: OutingStrings.emptyBannedLine(widget.kind), asset: ListingArt.shield)),
          );
        }
        return ListView(
          controller: _scroll,
          padding: DS.insets(l: 20, t: 14, r: 20, b: 20),
          children: [
            Container(
              decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(OutingLook.sectionRadius), boxShadow: OutingLook.sectionShadow),
              padding: DS.sym(v: 6),
              child: Column(children: [for (final b in _rows) _row(b)]),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) => CreateFlowScaffold(
        tone: OutingLook.tone(widget.kind),
        title: OutingStrings.bannedMembers,
        largeHeader: true,
        body: _body(),
        footer: const SizedBox.shrink(),
      );
}
