import 'dart:async';

import 'package:get/get.dart';

import '../../social/shared/data/social_me_api.dart';
import '../../social/shared/social_me_controller.dart';
import '../../buddy/shared/buddy_result.dart';
import '../../plan_limits/item_limit_models.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';

enum FeedChip { all, plans, events }

enum FeedLoad { idle, loading, ready, failed, offline, locationRequired }

/// One stream of the feed (plans of every city, or events of one city), keyset paged.
class FeedStream {
  FeedStream(this.kind);

  final OutingKind kind;
  final items = <Outing>[].obs;
  final state = FeedLoad.idle.obs;
  final moreFailed = false.obs;
  String? nextCursor;
  bool done = false;
  int seq = 0;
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

  /// Travel mode city picked by a Plus user (only for this screen; the stored event city is the GPS city).
  final travelCity = Rxn<EventCityRef>();

  /// Set by the screen: a 403 `PlusRequired` on a Travel mode city (the pick is already cleared).
  void Function(PlusRequiredData data)? onPlusRequired;
  bool _cityAsked = false;

  SocialMeController? get _me => SocialMeController.maybe;

  EventCityRef? get homeCity => _me?.eventCity;

  EventCityRef? get eventsCity => travelCity.value ?? homeCity;

  bool get travelModeOn => _me?.itemLimits.travelMode ?? false;

  bool get showsEvents => chip.value != FeedChip.plans;

  bool get showsPlans => chip.value != FeedChip.events;

  /// All: events of the city first (few, time bound, soonest first), then plans (newest first).
  List<Outing> get items => [if (showsEvents) ...events.items, if (showsPlans) ...plans.items];

  FeedLoad get state {
    final active = [if (showsEvents) events, if (showsPlans) plans];
    if (active.any((s) => s.state.value == FeedLoad.loading) && items.isEmpty) return FeedLoad.loading;
    if (items.isNotEmpty) return FeedLoad.ready;
    if (chip.value == FeedChip.events && events.state.value == FeedLoad.locationRequired) return FeedLoad.locationRequired;
    for (final s in active) {
      if (s.state.value == FeedLoad.offline) return FeedLoad.offline;
      if (s.state.value == FeedLoad.failed) return FeedLoad.failed;
    }
    return active.every((s) => s.state.value == FeedLoad.ready) ? FeedLoad.ready : FeedLoad.loading;
  }

  bool get hasMore => (showsEvents && !events.done) || (showsPlans && !plans.done);

  bool get moreFailed => (showsEvents && events.moreFailed.value) || (showsPlans && plans.moreFailed.value);

  /// Called once by the screen when it opens with a fresh GPS point: the server resolves and stores the event city.
  Future<void> rememberCity(GeoPoint? point) async {
    if (_cityAsked || point == null) return;
    _cityAsked = true;
    final r = await _meApi.setEventCity(point);
    if (r case BuddyOk<EventCityResult>(:final value)) {
      final city = value.eventCity;
      if (city != null && city.key != homeCity?.key) {
        _me?.applyEventCity(city);
        if (travelCity.value == null) await _reload(events);
      }
    }
  }

  Future<void> open() => Future.wait([if (showsEvents) _reload(events), if (showsPlans) _reload(plans)]);

  Future<void> setChip(FeedChip c) async {
    if (chip.value == c) return;
    chip.value = c;
    await Future.wait([
      if (showsEvents && events.state.value == FeedLoad.idle) _reload(events),
      if (showsPlans && plans.state.value == FeedLoad.idle) _reload(plans),
    ]);
  }

  Future<void> pickTravelCity(EventCityRef city) async {
    travelCity.value = city.key == homeCity?.key ? null : city;
    if (chip.value == FeedChip.plans) chip.value = FeedChip.events;
    await _reload(events);
  }

  Future<void> refresh() => Future.wait([if (showsEvents) _reload(events, force: true), if (showsPlans) _reload(plans, force: true)]);

  Future<void> _reload(FeedStream s, {bool force = false}) async {
    final seq = ++s.seq;
    s.moreFailed.value = false;
    final city = s.kind == OutingKind.event ? eventsCity?.key : null;
    if (s.kind == OutingKind.event && city == null) {
      s.items.clear();
      s.done = true;
      s.state.value = FeedLoad.locationRequired;
      return;
    }
    if (s.cityKey != city) s.items.clear();
    s.cityKey = city;
    s.state.value = FeedLoad.loading;
    final r = await _repo.feed(kind: s.kind, cityKey: city, limit: pageSize, force: force);
    if (seq != s.seq) return;
    _take(s, r, replace: true);
  }

  void _take(FeedStream s, OutingResult<OutingPageOf<Outing>> r, {required bool replace}) {
    switch (r) {
      case OutingOk<OutingPageOf<Outing>>(:final value):
        if (replace) {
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

  bool _moreRunning = false;

  /// Next page of the stream that is shown last and not finished (events before plans on All).
  Future<void> loadMore() async {
    if (_moreRunning) return;
    final s = showsEvents && !events.done ? events : (showsPlans && !plans.done ? plans : null);
    final cursor = s?.nextCursor;
    if (s == null || cursor == null || s.moreFailed.value || s.state.value == FeedLoad.loading) return;
    _moreRunning = true;
    final seq = s.seq;
    try {
      final r = await _repo.feed(kind: s.kind, cityKey: s.cityKey, cursor: cursor, limit: pageSize);
      if (seq == s.seq) _take(s, r, replace: false);
    } finally {
      _moreRunning = false;
    }
  }

  Future<void> retryMore() {
    events.moreFailed.value = false;
    plans.moreFailed.value = false;
    return loadMore();
  }
}
