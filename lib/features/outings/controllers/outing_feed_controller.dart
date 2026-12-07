import 'dart:async';

import 'package:get/get.dart';

import '../../social/shared/data/social_me_api.dart';
import '../../social/shared/social_me_controller.dart';
import '../../buddy/shared/buddy_result.dart';
import '../../explore/models/explore_models.dart' show DistrictRef, FeedSort;
import '../../plan_limits/item_limit_models.dart';
import '../data/outing_errors.dart';
import '../data/outing_paths.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';

enum FeedChip { all, plans, events, rides }

enum FeedLoad { idle, loading, ready, failed, offline, locationRequired }

/// One stream of the feed (plans or rides of every city, events of one city, or all three mixed), keyset paged.
class FeedStream {
  FeedStream(this.kind);

  /// Null = All: plans, rides and the events of the event city in one server stream, newest first.
  final OutingKind? kind;

  bool get followsCity => kind == null || kind == OutingKind.event;
  final items = <Outing>[].obs;
  final state = FeedLoad.idle.obs;
  final moreFailed = false.obs;
  final district = Rxn<DistrictRef>();
  String? nextCursor;
  bool done = false;
  int seq = 0;
  int? moreSeq;
  int? cityKey;
}

/// Public feed F1 / events of a city T1. Plans: every city. Events: the stored event city for everyone, another city
/// only with Travel mode (Plus); the server is the real gate (403 `PlusRequired`, 409 `LocationRequired`).
class OutingFeedController extends GetxController {
  OutingFeedController({OutingRepository? repository, SocialMeApi meApi = const SocialMeApi(), this.initial = FeedChip.all})
      : _repo = repository ?? OutingRepository.instance,
        _meApi = meApi;

  final OutingRepository _repo;
  final SocialMeApi _meApi;
  final FeedChip initial;

  static const int pageSize = 20;

  late final chip = initial.obs;
  final plans = FeedStream(OutingKind.plan);
  final events = FeedStream(OutingKind.event);
  final rides = FeedStream(OutingKind.ride);
  final mixed = FeedStream(null);

  /// Travel mode city picked by a Plus user (only for this screen; the stored event city is the GPS city).
  final travelCity = Rxn<EventCityRef>();

  /// Set by the screen: a 403 `PlusRequired` on a Travel mode city (the pick is already cleared).
  void Function(PlusRequiredData data)? onPlusRequired;
  bool _cityAsked = false;

  SocialMeController? get _me => SocialMeController.maybe;

  EventCityRef? get homeCity => _me?.eventCity;

  EventCityRef? get eventsCity => travelCity.value ?? homeCity;

  DistrictRef? get homeDistrict => _me?.eventDistrict;

  FeedStream get _cityStream => chip.value == FeedChip.all ? mixed : events;

  String? get eventsDistrict {
    final s = _cityStream;
    final answered = s.district.value;
    final ready = s.state.value == FeedLoad.ready;
    final travelling = travelCity.value != null;
    final own = homeDistrict;
    return answered?.name ?? (ready || travelling ? null : own?.name);
  }

  bool get travelModeOn => _me?.itemLimits.travelMode ?? false;

  bool get showsEvents => chip.value == FeedChip.all || chip.value == FeedChip.events;

  bool get showsPlans => chip.value == FeedChip.all || chip.value == FeedChip.plans;

  bool get showsRides => chip.value == FeedChip.all || chip.value == FeedChip.rides;

  /// The shown stream: All is one server-mixed stream.
  List<FeedStream> get _active => switch (chip.value) {
        FeedChip.all => [mixed],
        FeedChip.events => [events],
        FeedChip.rides => [rides],
        FeedChip.plans => [plans],
      };

  List<Outing> get items => [for (final s in _active) ...s.items];

  FeedLoad get state {
    final active = _active;
    if (active.any((s) => s.state.value == FeedLoad.loading) && items.isEmpty) return FeedLoad.loading;
    if (items.isNotEmpty) return FeedLoad.ready;
    if (chip.value == FeedChip.events && events.state.value == FeedLoad.locationRequired) return FeedLoad.locationRequired;
    for (final s in active) {
      if (s.state.value == FeedLoad.offline) return FeedLoad.offline;
      if (s.state.value == FeedLoad.failed) return FeedLoad.failed;
    }
    return active.every((s) => s.state.value == FeedLoad.ready) ? FeedLoad.ready : FeedLoad.loading;
  }

  bool get hasMore => _active.any((s) => !s.done);

  bool get moreFailed => _active.any((s) => s.moreFailed.value);

  /// Called once by the screen when it opens with a fresh GPS point: the server resolves and stores the event city.
  Future<void> rememberCity(GeoPoint? point) async {
    if (_cityAsked || point == null) return;
    _cityAsked = true;
    final r = await _meApi.setEventCity(point);
    if (r case BuddyOk<EventCityResult>(:final value)) {
      final city = value.eventCity;
      final moved = city != null && city.key != homeCity?.key;
      final redistricted = _me?.me.value != null && value.district?.id != homeDistrict?.id;
      _me?.applyEventCity(value);
      if ((!moved && !redistricted) || travelCity.value != null) return;
      // Same city key, other district: the stored and the running answer of this request are both the old one.
      if (redistricted) {
        _repo.abandonRead(OutingPaths.feed);
        events.district.value = null;
        mixed.district.value = null;
      }
      await _reloadCity(force: redistricted);
    }
  }

  /// The event city changed: the shown city stream reloads, the other one reloads when its chip opens.
  Future<void> _reloadCity({bool force = false}) {
    final shown = _cityStream;
    for (final s in [events, mixed]) {
      if (s == shown || s.state.value == FeedLoad.idle) continue;
      s.seq++;
      s.items.clear();
      s.district.value = null;
      s.state.value = FeedLoad.idle;
    }
    return _reload(shown, force: force);
  }

  Future<void> open() => Future.wait([for (final s in _active) _reload(s)]);

  Future<void> setChip(FeedChip c) async {
    if (chip.value == c) return;
    chip.value = c;
    await Future.wait([
      for (final s in _active)
        if (s.state.value == FeedLoad.idle) _reload(s),
    ]);
  }

  Future<void> pickTravelCity(EventCityRef city) async {
    travelCity.value = city.key == homeCity?.key ? null : city;
    if (chip.value == FeedChip.plans || chip.value == FeedChip.rides) chip.value = FeedChip.events;
    await _reloadCity();
  }

  Future<void> refresh() => Future.wait([for (final s in _active) _reload(s, force: true)]);

  Future<void> _reload(FeedStream s, {bool force = false}) async {
    final seq = ++s.seq;
    s.moreFailed.value = false;
    final city = s.followsCity ? eventsCity?.key : null;
    if (s.kind == OutingKind.event && city == null) {
      s.items.clear();
      s.district.value = null;
      s.done = true;
      s.state.value = FeedLoad.locationRequired;
      return;
    }
    if (s.cityKey != city) {
      s.items.clear();
      s.district.value = null;
    }
    s.cityKey = city;
    s.state.value = FeedLoad.loading;
    final r = await _page(s, force: force);
    if (seq != s.seq) return;
    _take(s, r, replace: true);
    if (s.items.isEmpty && !s.done) await _more(s);
  }

  void _take(FeedStream s, OutingResult<OutingPageOf<Outing>> r, {required bool replace}) {
    switch (r) {
      case OutingOk<OutingPageOf<Outing>>(:final value):
        if (replace) {
          s.district.value = value.district;
          s.items.assignAll(value.items);
        } else {
          final known = s.items.map((o) => o.tripId).toSet();
          s.items.addAll(value.items.where((o) => known.add(o.tripId)));
        }
        s.nextCursor = value.nextCursor;
        s.done = value.nextCursor == null;
        s.moreFailed.value = false;
        s.state.value = FeedLoad.ready;
      case OutingErr<OutingPageOf<Outing>>(:final failure):
        if (!replace && failure is! OutingPlaceRefused && failure is! OutingPlusRequired) {
          s.moreFailed.value = true;
          return;
        }
        s.done = true;
        if (failure is OutingPlaceRefused) {
          s.items.clear();
          s.district.value = null;
          s.state.value = FeedLoad.locationRequired;
        } else if (failure is OutingPlusRequired) {
          if (travelCity.value != null) onPlusRequired?.call(failure.data);
          travelCity.value = null;
          s.state.value = FeedLoad.idle;
          unawaited(_reload(s));
        } else if (s.items.isEmpty) {
          s.state.value = failure is OutingOffline ? FeedLoad.offline : FeedLoad.failed;
        } else {
          s.state.value = FeedLoad.ready;
        }
    }
  }

  /// Next page of the shown stream.
  Future<void> loadMore() async {
    final s = _active.where((s) => !s.done).firstOrNull;
    if (s == null || s.nextCursor == null || s.moreFailed.value || s.state.value == FeedLoad.loading) return;
    final before = s.items.length;
    final seq = s.seq;
    await _more(s);
    // That stream ended without a new row: nothing changed on screen, so the next stream is asked at once.
    if (seq == s.seq && s.done && s.items.length == before) await loadMore();
  }

  /// Asks on until the stream shows a new row, ends or fails: a merged page can be empty and still have a cursor.
  Future<void> _more(FeedStream s) async {
    final seq = s.seq;
    if (s.moreSeq == seq) return;
    s.moreSeq = seq;
    final before = s.items.length;
    try {
      var sent = s.nextCursor;
      while (sent != null) {
        final r = await _page(s, cursor: sent);
        if (seq != s.seq) return;
        _take(s, r, replace: false);
        if (r is! OutingOk<OutingPageOf<Outing>> || s.items.length > before) return;
        if (s.nextCursor == sent) {
          s.nextCursor = null;
          s.done = true;
        }
        sent = s.nextCursor;
      }
    } finally {
      if (s.moreSeq == seq) s.moreSeq = null;
    }
  }

  Future<OutingResult<OutingPageOf<Outing>>> _page(FeedStream s, {String? cursor, bool force = false}) => s.kind == null
      ? _repo.feed(all: true, sort: FeedSort.newest, cityKey: s.cityKey, cursor: cursor, limit: pageSize, force: force)
      : _repo.feed(kind: s.kind, cityKey: s.cityKey, cursor: cursor, limit: pageSize, force: force);

  Future<void> retryMore() {
    mixed.moreFailed.value = false;
    events.moreFailed.value = false;
    rides.moreFailed.value = false;
    plans.moreFailed.value = false;
    return loadMore();
  }
}
