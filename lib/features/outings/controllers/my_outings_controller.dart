import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../data/outing_errors.dart';
import '../data/outing_paths.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../outing_nav.dart';

/// One list of `/my-outings` (tab + chip): first page painted from the phone snapshot, then revalidated (ETag).
class OutingListState {
  OutingListState(this.tab, this.kind, {this.requested = false});

  final MyOutingsTab tab;
  final OutingKind? kind;

  /// The caller's Waiting join requests (`tab=requested`), shown above the Joined cards.
  final bool requested;

  final items = <Outing>[].obs;
  final loading = false.obs;
  final loadingMore = false.obs;
  final failed = false.obs;
  final offline = false.obs;
  final loaded = false.obs;
  String? nextCursor;
  String? error;
  int seq = 0;

  bool get hasMore => nextCursor != null;
}

/// The lists of My Trips, My Events and the hub pages: tabs own / Joined / Past per kind, plus the owned list of both kinds.
/// The Joined tab is two server lists: the caller's open requests first, then the outings he joined.
class MyOutingsController extends GetxController {
  MyOutingsController({OutingRepository? repository}) : _repo = repository ?? OutingRepository.instance;

  static MyOutingsController get to =>
      Get.isRegistered<MyOutingsController>() ? Get.find<MyOutingsController>() : Get.put(MyOutingsController(), permanent: true);

  static MyOutingsController? get maybe => Get.isRegistered<MyOutingsController>() ? Get.find<MyOutingsController>() : null;

  static const int pageSize = 20;
  static const Duration resumeGap = Duration(seconds: 30);

  final OutingRepository _repo;
  final Map<String, OutingListState> _lists = {};
  final Map<String, DateTime> _loadedAt = {};
  AppLifecycleListener? _lifecycle;

  static String _key(MyOutingsTab tab, OutingKind? kind, {bool requested = false}) =>
      '${requested ? OutingMineTab.requested : tab.wire}:${kind?.wire ?? 'all'}';

  static String _keyOf(OutingListState s) => _key(s.tab, s.kind, requested: s.requested);

  OutingListState list(MyOutingsTab tab, OutingKind? kind) => _lists.putIfAbsent(_key(tab, kind), () => OutingListState(tab, kind));

  /// Open join requests of the Joined tab (same chip).
  OutingListState requested(OutingKind? kind) =>
      _lists.putIfAbsent(_key(MyOutingsTab.joined, kind, requested: true), () => OutingListState(MyOutingsTab.joined, kind, requested: true));

  /// What a tab paints, in order: on Joined the open requests come before the joined outings.
  List<OutingListState> sources(MyOutingsTab tab, OutingKind? kind) =>
      tab == MyOutingsTab.joined ? [requested(kind), list(tab, kind)] : [list(tab, kind)];

  /// Owned plans and events of both kinds; the offline map warm-up reads it (the hub pages load per kind).
  OutingListState get mineAll => list(MyOutingsTab.mine, null);

  Future<void> ensureMineAll() => ensure(MyOutingsTab.mine, null);

  @override
  void onInit() {
    super.onInit();
    _lifecycle = AppLifecycleListener(onResume: refreshIfStale);
    _repo.changes.addListener(_onChange);
  }

  @override
  void onClose() {
    _repo.changes.removeListener(_onChange);
    _lifecycle?.dispose();
    super.onClose();
  }

  // A write of this user (create, edit, delete, join, leave): a deleted one goes at once, the shown lists ask again.
  void _onChange() {
    final removed = _repo.changes.value?.removedId;
    if (removed != null) removeLocal(removed);
    unawaited(reloadAll());
  }

  static String _wire(OutingListState s) => s.requested
      ? OutingMineTab.requested
      : switch (s.tab) {
          MyOutingsTab.mine => OutingMineTab.mine,
          MyOutingsTab.joined => OutingMineTab.joined,
          MyOutingsTab.past => OutingMineTab.past,
        };

  /// Paints the snapshot first (no skeleton when there is one), then asks the server.
  Future<void> ensure(MyOutingsTab tab, OutingKind? kind) async {
    await Future.wait([
      for (final s in sources(tab, kind))
        if (!s.loaded.value && !s.loading.value) _load(s),
    ]);
  }

  Future<void> load(MyOutingsTab tab, OutingKind? kind, {bool force = false}) =>
      Future.wait([for (final s in sources(tab, kind)) _load(s, force: force)]);

  Future<void> _load(OutingListState s, {bool force = false}) async {
    final kind = s.kind;
    final seq = ++s.seq;
    s.loading.value = true;
    s.failed.value = false;
    // The phone snapshot is only for the first paint: on a reload it would bring back a removed row.
    if (s.items.isEmpty && !s.loaded.value) {
      var seed = (await _repo.cachedMine(tab: _wire(s), kind: kind))?.items;
      // Offline: the warm-up saves the owned list of both kinds only.
      if (seed == null && kind != null && s.tab == MyOutingsTab.mine) {
        final all = await _repo.cachedMine(tab: _wire(s));
        seed = all?.items.where((o) => o.kind == kind).toList();
      }
      if (seq != s.seq) return;
      if (seed != null && s.items.isEmpty) s.items.assignAll(seed);
    }
    final r = await _repo.mine(tab: _wire(s), kind: kind, limit: pageSize, force: force);
    if (seq != s.seq) return;
    switch (r) {
      case OutingOk<OutingPageOf<Outing>>(:final value):
        s.items.assignAll(value.items);
        s.nextCursor = value.nextCursor;
        s.offline.value = false;
        s.loaded.value = true;
        _loadedAt[_keyOf(s)] = DateTime.now();
      case OutingErr<OutingPageOf<Outing>>(:final failure):
        s.offline.value = failure is OutingOffline && s.items.isNotEmpty;
        s.error = ErrorMessages.messageFor(failure);
        s.failed.value = s.items.isEmpty;
        s.nextCursor = null;
    }
    s.loading.value = false;
  }

  /// Next page of the first list of the tab that still has one (open requests before joined outings).
  Future<void> loadMore(MyOutingsTab tab, OutingKind? kind) async {
    final all = sources(tab, kind);
    if (all.any((s) => s.loading.value || s.loadingMore.value)) return;
    final s = all.where((s) => s.hasMore).firstOrNull;
    final cursor = s?.nextCursor;
    if (s == null || cursor == null) return;
    final seq = s.seq;
    s.loadingMore.value = true;
    final r = await _repo.mine(tab: _wire(s), kind: kind, cursor: cursor, limit: pageSize);
    s.loadingMore.value = false;
    if (seq != s.seq) return;
    if (r case OutingOk<OutingPageOf<Outing>>(:final value)) {
      final known = s.items.map((o) => o.tripId).toSet();
      s.items.addAll(value.items.where((o) => known.add(o.tripId)));
      s.nextCursor = value.nextCursor;
    }
  }

  /// Back to the Trips tab or the app: refresh only the lists already shown, at most every 30 s.
  Future<void> refreshIfStale() async {
    final now = DateTime.now();
    for (final s in _lists.values.toList()) {
      if (!s.loaded.value) continue;
      final at = _loadedAt[_keyOf(s)];
      if (at != null && now.difference(at) < resumeGap) continue;
      unawaited(_load(s));
    }
  }

  /// A list hint (limits, create, delete, join): every list loaded so far revalidates.
  Future<void> reloadAll() async {
    await Future.wait([for (final s in _lists.values.toList()) if (s.loaded.value || s.loading.value || s.items.isNotEmpty) _load(s, force: true)]);
  }

  void removeLocal(String tripId) {
    for (final s in _lists.values) {
      s.items.removeWhere((o) => o.tripId == tripId);
    }
  }

  void clear() {
    _lists.clear();
    _loadedAt.clear();
  }
}
