import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../config/app_tabs.dart';
import '../../../controllers/auth_controller.dart';
import '../../owner_core/data/single_flight.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../../social/shared/social_me_controller.dart';
import '../models/explore_models.dart';
import '../next_up/next_up_controller.dart';

/// Explore home (E-B1): ONE call `GET /trips/explore`; a reload never hides shown data.
class ExploreHomeController extends GetxController with WidgetsBindingObserver {
  ExploreHomeController({OutingRepository? repository, DateTime Function()? clock, this.userIdOf})
      : _repo = repository ?? OutingRepository.instance,
        _clock = clock ?? DateTime.now;

  static ExploreHomeController? get maybe => Get.isRegistered<ExploreHomeController>() ? Get.find<ExploreHomeController>() : null;

  static ExploreHomeController get to => maybe ?? Get.put(ExploreHomeController());

  static const Duration minGap = Duration(seconds: 30);

  /// The server shares the rail ids this long (Backend `OutingFeedCache.Ttl`): an answer asked sooner after a write
  /// can still hold the old rails, so it does not start [minGap].
  static const Duration serverRailAge = Duration(seconds: 15);

  final OutingRepository _repo;
  final DateTime Function() _clock;
  final String? Function()? userIdOf;

  final home = Rxn<ExploreHome>();

  /// Nothing is shown yet and the first answer is on its way (E-S2).
  final firstLoading = true.obs;

  /// The last load failed with a non-connection error and nothing is shown (E-S4).
  final failed = false.obs;

  /// The last load failed with a connection error and nothing is shown (E-S3).
  final offline = false.obs;

  SingleFlight<void> _flight = SingleFlight<void>();
  final _latest = LatestOnly();
  final _workers = <Worker>[];
  DateTime? _lastLoad;
  DateTime? _changedAt;
  String? _shownSig;
  String? _loadedFor;
  bool _opened = false;

  String? get _userId {
    final f = userIdOf;
    if (f != null) return f();
    return Get.isRegistered<AuthController>() ? Get.find<AuthController>().user.value?.id : null;
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _repo.changes.addListener(_onChange);
    // The trip card above the rails lives and dies with Explore; it asks nothing until Explore is built.
    if (NextUpController.maybe == null) Get.put(NextUpController(repository: _repo, userIdOf: userIdOf));
    _loadedFor = _userId;
    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      _workers.add(ever<int>(auth.tabIndex, (i) {
        if (i == AppTabs.home && _opened) unawaited(load());
      }));
      _workers.add(ever(auth.user, (_) => _onUser()));
    }
  }

  // The first call is made when Explore is first built (`ExploreHomeBody`), never at session start.
  bool get _onExplore => !Get.isRegistered<AuthController>() || Get.find<AuthController>().tabIndex.value == AppTabs.home;

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _repo.changes.removeListener(_onChange);
    for (final w in _workers) {
      w.dispose();
    }
    _latest.cancel();
    if (NextUpController.maybe != null) Get.delete<NextUpController>(force: true);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !isClosed && _opened && _onExplore) unawaited(load());
  }

  // A write of this user: ask once now; a running request may be older than the write, so it is dropped.
  void _onChange() {
    _changedAt = _clock();
    _lastLoad = null;
    if (!_opened) return;
    _latest.cancel();
    _flight = SingleFlight<void>();
    unawaited(load(force: true));
  }

  void _onUser() {
    final id = _userId;
    if (id == _loadedFor) return;
    _loadedFor = id;
    _latest.cancel();
    // The running request belongs to the old user: joining it would leave the skeleton up for ever.
    _flight = SingleFlight<void>();
    home.value = null;
    _shownSig = null;
    _lastLoad = null;
    _changedAt = null;
    failed.value = false;
    offline.value = false;
    firstLoading.value = true;
    if (id != null && _opened) unawaited(load(force: true));
  }

  /// Skipped inside [minGap] of the last good answer unless [force] (pull-to-refresh, Retry).
  Future<void> load({bool force = false}) {
    _opened = true;
    final last = _lastLoad;
    if (!force && last != null && _clock().difference(last) < minGap) return Future.value();
    return _flight.run(() => _load(force));
  }

  /// Pull-to-refresh: the explore answer and the quiet social refresh (counts of the header).
  Future<void> reload() => Future.wait<void>([load(force: true), ?SocialMeController.maybe?.refreshQuiet()]);

  Future<void> _load(bool force) async {
    final ticket = _latest.next();
    if (home.value == null) firstLoading.value = true;
    final asked = _clock();
    final OutingResult<ExploreHome> r;
    try {
      r = await _repo.exploreHome(force: force || _changedAt != null);
    } catch (_) {
      if (isClosed || !_latest.isLatest(ticket)) return;
      if (home.value == null) failed.value = true;
      firstLoading.value = false;
      return;
    }
    if (isClosed || !_latest.isLatest(ticket)) return;
    switch (r) {
      case OutingOk<ExploreHome>(:final value):
        final changed = _changedAt;
        if (changed == null || asked.difference(changed) >= serverRailAge) {
          _changedAt = null;
          _lastLoad = _clock();
        }
        failed.value = false;
        offline.value = false;
        final sig = signatureOf(value);
        if (sig != _shownSig || home.value == null) {
          _shownSig = sig;
          home.value = value;
        }
      case OutingErr<ExploreHome>(:final failure):
        if (home.value == null) {
          offline.value = failure is OutingOffline;
          failed.value = failure is! OutingOffline;
        }
    }
    firstLoading.value = false;
  }

  /// Everything a section draws; an equal answer is not assigned again, so the page does not rebuild.
  static String signatureOf(ExploreHome h) => [
        for (final p in h.travellers) 'p${p.userId}|${p.name}|${p.photo}|${p.activeLine}|${p.plus}|${p.homeCity}',
        for (final o in h.trending) 't${_outing(o)}',
        for (final o in h.upcoming) 'u${_outing(o)}',
        for (final o in h.latestEvents) 'e${_outing(o)}',
        for (final d in h.destinations) 'd${d.cityKey}|${d.name}|${d.state}|${d.imageUrl}|${d.coverUrl}|${d.activePlans}',
      ].join(';');

  static String _outing(Outing o) => '${o.tripId}|${o.kind.wire}|${o.title}|${o.city.name}|${o.placeName}|${o.when.toJson()}|${o.goingCount}|${o.seatsLeft}';
}
