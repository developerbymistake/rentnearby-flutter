import 'package:get/get.dart';

import '../../../outings/data/outing_errors.dart';
import '../../../outings/data/outing_join_repository.dart';
import '../../../outings/models/outing_inbox_models.dart';
import '../../../outings/models/outing_models.dart';
import '../data/notices_api.dart';

/// One traveller notice tab (`GET /notifications/notices?tab=all|plans`, frame N1). Loads only when its tab is first shown.
class OutingNoticesController extends GetxController {
  OutingNoticesController({required this.tab, OutingJoinRepository? repo, NoticesApi api = const NoticesApi()})
      : _repo = repo ?? OutingJoinRepository.instance,
        _api = api;

  final NoticeTab tab;
  final OutingJoinRepository _repo;
  final NoticesApi _api;

  final rows = <NoticeRow>[].obs;
  final loading = false.obs;
  final loadingMore = false.obs;
  final failed = false.obs;
  final offline = false.obs;
  final loaded = false.obs;
  String? _cursor;
  int _gen = 0;

  bool get hasMore => _cursor != null;

  Future<void> refreshFirstPage() async {
    final gen = ++_gen;
    loading.value = rows.isEmpty;
    final r = await _repo.notices(tab, force: true);
    if (gen != _gen) return;
    loading.value = false;
    switch (r) {
      case OutingOk<OutingPageOf<NoticeRow>>(:final value):
        rows.assignAll(value.items);
        _cursor = value.nextCursor;
        failed.value = false;
        offline.value = false;
        loaded.value = true;
      case OutingErr<OutingPageOf<NoticeRow>>(:final failure):
        failed.value = true;
        offline.value = failure is OutingOffline;
    }
  }

  Future<void> loadMore() async {
    final c = _cursor;
    if (c == null || loadingMore.value || loading.value) return;
    final gen = _gen;
    loadingMore.value = true;
    final r = await _repo.notices(tab, cursor: c);
    loadingMore.value = false;
    if (gen != _gen) return;
    if (r case OutingOk<OutingPageOf<NoticeRow>>(:final value)) {
      final known = rows.map((n) => n.id).toSet();
      rows.addAll(value.items.where((n) => !known.contains(n.id)));
      _cursor = value.nextCursor;
    }
  }

  Future<void> markRead(String id) async {
    final i = rows.indexWhere((n) => n.id == id);
    if (i < 0 || rows[i].read) return;
    final n = rows[i];
    rows[i] = NoticeRow(id: n.id, kind: n.kind, actor: n.actor, tripId: n.tripId, tripTitle: n.tripTitle, tripKind: n.tripKind, placeName: n.placeName, createdAt: n.createdAt, read: true, count: n.count);
    await _api.markRead(id);
  }

  void Function() clearLocal() {
    final keepRows = rows.toList();
    final keepCursor = _cursor;
    _gen++;
    rows.clear();
    _cursor = null;
    loading.value = false;
    loadingMore.value = false;
    return () {
      rows.assignAll(keepRows);
      _cursor = keepCursor;
    };
  }

  void markAllReadLocal() {
    if (!rows.any((n) => !n.read)) return;
    rows.assignAll([for (final n in rows) n.read ? n : NoticeRow(id: n.id, kind: n.kind, actor: n.actor, tripId: n.tripId, tripTitle: n.tripTitle, tripKind: n.tripKind, placeName: n.placeName, createdAt: n.createdAt, read: true, count: n.count)]);
  }
}
