import 'dart:async';

import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../../utils/app_toast.dart';
import '../../social/shared/social_live.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';
import '../models/outing_requests.dart';
import '../outing_strings.dart';

enum PlacesLoad { idle, loading, ready, failed }

/// Places of one plan (frames 12, 13, D2). Edits are local first; the list is saved on reorder end, on leaving the
/// screen, or after 3 s without a change. A version conflict reloads the server list and says so once.
class OutingPlacesController extends GetxController {
  OutingPlacesController({required this.tripId, this.kind = OutingKind.plan, OutingRepository? repository})
      : _repo = repository ?? OutingRepository.instance;

  final String tripId;
  final OutingKind kind;
  final OutingRepository _repo;

  static const int maxPlaces = 60;
  static const int maxDays = 6;
  static const Duration idleSave = Duration(seconds: 3);

  final items = <OutingPlace>[].obs;
  final state = PlacesLoad.idle.obs;
  final saving = false.obs;

  /// Why the first load failed; set before [state] turns to failed.
  String? loadError;

  int _version = 0;
  List<OutingPlace> _saved = const [];
  bool _dirty = false;
  Timer? _idle;
  int _holders = 0;
  Worker? _hint;
  Future<void>? _running;

  int get version => _version;
  bool get dirty => _dirty;
  bool get atCap => items.length >= maxPlaces;
  bool get hasDays => items.any((p) => p.day != null);

  static String tagOf(String tripId) => 'outing-places-$tripId';

  static OutingPlacesController? of(String tripId) =>
      Get.isRegistered<OutingPlacesController>(tag: tagOf(tripId)) ? Get.find<OutingPlacesController>(tag: tagOf(tripId)) : null;

  static OutingPlacesController acquire(String tripId, {OutingKind kind = OutingKind.plan, OutingPlacesController Function()? create}) {
    final c = of(tripId) ?? Get.put<OutingPlacesController>(create?.call() ?? OutingPlacesController(tripId: tripId, kind: kind), tag: tagOf(tripId));
    c._holders++;
    return c;
  }

  static Future<void> release(String tripId) async {
    final c = of(tripId);
    if (c == null) return;
    c._holders--;
    if (c._holders > 0) return;
    await c.flush();
    if (c._holders <= 0 && of(tripId) == c) Get.delete<OutingPlacesController>(tag: tagOf(tripId));
  }

  @override
  void onInit() {
    super.onInit();
    _hint = ever<int>(SocialLive.trip(tripId, PlanScopes.places), (_) {
      if (!_dirty) load(force: true);
    });
  }

  @override
  void onClose() {
    _idle?.cancel();
    _hint?.dispose();
    super.onClose();
  }

  Future<void> load({bool force = false}) async {
    if (state.value == PlacesLoad.idle || items.isEmpty) state.value = PlacesLoad.loading;
    final r = await _repo.places(tripId, force: force);
    if (_dirty) return;
    switch (r) {
      case OutingOk<OutingPlaces>(:final value):
        _apply(value);
      case OutingErr<OutingPlaces>(:final failure):
        if (items.isNotEmpty) return;
        loadError = ErrorMessages.messageFor(failure, kind: kind, fallback: OutingStrings.failed);
        state.value = PlacesLoad.failed;
    }
  }

  void _apply(OutingPlaces p) {
    _version = p.version;
    _saved = List.unmodifiable(p.items);
    items.assignAll(p.items);
    state.value = PlacesLoad.ready;
  }

  /// Frame 12 "Done": the picked spots are appended in pick order; already added ids are kept once.
  bool addAll(List<OutingPlace> picked) {
    final known = items.map((p) => p.spotId).toSet();
    final fresh = [for (final p in picked) if (known.add(p.spotId)) p];
    if (fresh.isEmpty) return true;
    if (items.length + fresh.length > maxPlaces) {
      AppToast.info(OutingStrings.placesCap(kind));
      return false;
    }
    items.addAll(fresh);
    _touch();
    return true;
  }

  void remove(String spotId) {
    items.removeWhere((p) => p.spotId == spotId);
    _touch();
  }

  void reorder(int from, int to) {
    if (from < 0 || from >= items.length) return;
    final target = to > from ? to - 1 : to;
    if (target == from || target < 0 || target > items.length - 1) return;
    final p = items.removeAt(from);
    items.insert(target, p);
    _touch(idle: false);
  }

  /// D2 drag inside one day: [from] / [to] are positions in that day's list (reorderable-list convention).
  void reorderInDay(int day, int from, int to, {int days = maxDays}) {
    final same = [for (var k = 0; k < items.length; k++) if (dayIn(items[k], days) == day) k];
    if (from < 0 || from >= same.length) return;
    final target = to > from ? to - 1 : to;
    if (target == from || target < 0 || target >= same.length) return;
    final order = [for (final k in same) items[k]];
    final p = order.removeAt(from);
    order.insert(target, p);
    final next = List<OutingPlace>.of(items);
    for (var n = 0; n < same.length; n++) {
      next[same[n]] = order[n].withDay(day);
    }
    items.assignAll([for (final q in next) _dated(q, days)]);
    _touch(idle: false);
  }

  /// D2: moves one place inside its day (by +1 / -1 among that day's places).
  void moveInDay(String spotId, int by, {int days = maxDays}) {
    final i = items.indexWhere((p) => p.spotId == spotId);
    if (i < 0) return;
    final day = dayIn(items[i], days);
    final same = [for (var k = 0; k < items.length; k++) if (dayIn(items[k], days) == day) k];
    final at = same.indexOf(i);
    final to = at + by;
    if (to < 0 || to >= same.length) return;
    final j = same[to];
    final a = items[i], b = items[j];
    items[i] = _dated(b, days);
    items[j] = _dated(a, days);
    _touch(idle: false);
  }

  /// D2: every place gets an explicit day on the first board change (a day-less place counts as Day 1).
  void moveToDay(String spotId, int day, {int days = maxDays}) {
    if (day < 1 || day > maxDays) return;
    final i = items.indexWhere((p) => p.spotId == spotId);
    if (i < 0) return;
    final next = [for (final p in items) _dated(p, days)];
    final moved = next.removeAt(i).withDay(day);
    final lastOfDay = next.lastIndexWhere((p) => (p.day ?? 1) == day);
    next.insert(lastOfDay < 0 ? next.length : lastOfDay + 1, moved);
    items.assignAll(next);
    _touch(idle: false);
  }

  /// A place with no day, or a day past the plan's last date (dates were shortened), counts as the first.
  static int dayIn(OutingPlace p, int days) {
    final d = p.day ?? 1;
    return d > days ? 1 : d;
  }

  static OutingPlace _dated(OutingPlace p, int days) => p.day == dayIn(p, days) ? p : p.withDay(dayIn(p, days));

  List<OutingPlace> ofDay(int day, {int days = maxDays}) => [for (final p in items) if (dayIn(p, days) == day) p];

  int get dayCount {
    var n = 1;
    for (final p in items) {
      final d = p.day ?? 1;
      if (d > n) n = d;
    }
    return n;
  }

  void _touch({bool idle = true}) {
    _dirty = true;
    _idle?.cancel();
    if (idle) {
      _idle = Timer(idleSave, flush);
    } else {
      unawaited(flush());
    }
  }

  /// Saves now when something changed (reorder end, leave screen, idle timer). One save at a time; a change during a
  /// save runs one more save after it.
  Future<void> flush() async {
    _idle?.cancel();
    final running = _running;
    if (running != null) {
      await running;
      if (_dirty) return flush();
      return;
    }
    if (!_dirty) return;
    final f = _save();
    _running = f;
    try {
      await f;
    } finally {
      _running = null;
    }
    if (_dirty && _retryable) return flush();
  }

  bool _retryable = true;

  Future<void> _save() async {
    _dirty = false;
    saving.value = true;
    final sent = List<OutingPlace>.of(items);
    final r = await _repo.putPlaces(
      tripId,
      PutPlacesBody(version: _version, places: [for (final p in sent) (spotId: p.spotId, day: p.day)]),
    );
    saving.value = false;
    switch (r) {
      case OutingOk<OutingPlaces>(:final value):
        _retryable = true;
        if (_dirty) {
          _version = value.version;
          _saved = List.unmodifiable(value.items);
        } else {
          _apply(value);
        }
      case OutingErr<OutingPlaces>(:final failure):
        _retryable = false;
        _dirty = false;
        if (failure is OutingVersionConflict) {
          AppToast.info(OutingStrings.versionConflict(kind));
          await load(force: true);
          return;
        }
        items.assignAll(_saved);
        final line = switch (failure) {
          OutingOffline(slow: false) => OutingStrings.offlineAction,
          OutingLocked() => OutingStrings.lockedToast(kind),
          _ => ErrorMessages.messageFor(failure, kind: kind, fallback: OutingStrings.failed),
        };
        if (line != null) AppToast.error(line);
    }
  }
}
