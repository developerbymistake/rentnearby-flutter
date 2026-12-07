import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../config/app_tabs.dart';
import '../../../controllers/auth_controller.dart';
import '../../owner_core/data/single_flight.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_paths.dart';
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

  static ExploreHomeController get to => maybe ?? Get.put(ExploreHomeController(), permanent: true);

  static const Duration deadline = Duration(seconds: 20);

  static const String snapshotName = 'explore';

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
  final _pending = <Timer>{};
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
    if (NextUpController.maybe == null) Get.put(NextUpController(repository: _repo, userIdOf: userIdOf), permanent: true);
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
    for (final t in _pending) {
      t.cancel();
    }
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

  // Ends at the answer or at [deadline]; after the deadline the next load asks anew and a late answer still fills an empty Home.
  Future<void> _load(bool force) {
    final ticket = _latest.next();
    if (home.value == null) {
      failed.value = false;
      offline.value = false;
      firstLoading.value = true;
      unawaited(_showSaved());
    }
    final done = Completer<void>();
    final timer = Timer(deadline, () {
      if (!isClosed && _latest.isLatest(ticket)) {
        _repo.abandonRead(OutingPaths.explore);
        if (home.value == null) failed.value = true;
        firstLoading.value = false;
      }
      done.complete();
    });
    _pending.add(timer);
    unawaited(_ask(ticket, force).whenComplete(() {
      timer.cancel();
      _pending.remove(timer);
      if (!done.isCompleted) done.complete();
    }));
    return done.future;
  }

  Future<void> _ask(int ticket, bool force) async {
    final user = _userId;
    final asked = _clock();
    final OutingResult<ExploreHome> r;
    try {
      r = await _repo.exploreHome(force: force || _changedAt != null);
    } catch (_) {
      if (isClosed || user != _userId || !_latest.isLatest(ticket)) return;
      if (home.value == null) failed.value = true;
      firstLoading.value = false;
      return;
    }
    if (isClosed || user != _userId) return;
    if (!_latest.isLatest(ticket)) {
      if (home.value == null && r is OutingOk<ExploreHome>) _show(r.value);
      return;
    }
    switch (r) {
      case OutingOk<ExploreHome>(:final value):
        final changed = _changedAt;
        if (changed == null || asked.difference(changed) >= serverRailAge) {
          _changedAt = null;
          _lastLoad = _clock();
        }
        _show(value);
        _save();
      case OutingErr<ExploreHome>(:final failure):
        if (home.value == null) {
          offline.value = failure is OutingOffline;
          failed.value = failure is! OutingOffline;
        }
    }
    firstLoading.value = false;
  }

  void _show(ExploreHome value) {
    failed.value = false;
    offline.value = false;
    final sig = signatureOf(value);
    if (sig != _shownSig || home.value == null) {
      _shownSig = sig;
      home.value = value;
    }
    firstLoading.value = false;
  }

  bool get _loggingOut => Get.isRegistered<AuthController>() && Get.find<AuthController>().cleaningUp.value;

  void _save() {
    if (_loggingOut) return;
    final key = _repo.cache.keyFor(OutingPaths.explore);
    final body = key == null ? null : _repo.cache.body(key);
    if (body != null) unawaited(_repo.cache.saveSnapshot(snapshotName, body).catchError((_) {}));
  }

  Future<void> _showSaved() async {
    final user = _userId;
    try {
      final saved = await _repo.cache.readSnapshot(snapshotName);
      if (saved == null || isClosed || user != _userId || home.value != null) return;
      _show(ExploreHome.fromJson(OutingRepository.dataOf(saved)));
    } catch (_) {}
  }

  /// Everything a section draws; an equal answer is not assigned again, so the page does not rebuild.
  static String signatureOf(ExploreHome h) => [
        for (final p in h.travellers) 'p${p.userId}|${p.name}|${p.photo}|${p.activeLine}|${p.plus}|${p.homeCity}',
        for (final o in h.trending) 't${_outing(o)}',
        for (final o in h.upcoming) 'u${_outing(o)}',
        for (final o in h.latestEvents) 'e${_outing(o)}',
        for (final o in h.rideSquads) 'r${_outing(o)}|${o.meetName}|${o.coverUrl}',
        for (final d in h.destinations) 'd${d.cityKey}|${d.name}|${d.state}|${d.imageUrl}|${d.coverUrl}|${d.activePlans}',
      ].join(';');

  static String _outing(Outing o) => '${o.tripId}|${o.kind.wire}|${o.title}|${o.city.name}|${o.placeName}|${o.when.toJson()}|${o.goingCount}|${o.seatsLeft}';
}
