import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../config/app_tabs.dart';
import '../../../controllers/auth_controller.dart';
import '../../../navigation/traveller_gate.dart';
import '../../buddy/buddy_live.dart';
import '../../buddy/shared/buddy_json.dart';
import '../../outings/data/outing_cache.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../social/shared/social_live.dart';
import '../../trip/travel_find.dart';
import '../../trip/utils/trip_enquiry_rules.dart';
import 'next_up_models.dart';
import 'next_up_repository.dart';

typedef NextUpTabs = ({bool stays, bool taxi});

class NextUpController extends GetxController with WidgetsBindingObserver {
  NextUpController({OutingRepository? repository, DateTime Function()? clock, this.userIdOf, NextUpTabs Function()? tabs, OutingBox? box})
      : _repository = repository,
        _box = box ?? GetStorageOutingBox('GetStorage'),
        _clock = clock ?? DateTime.now,
        _tabs = tabs;

  static NextUpController? get maybe => Get.isRegistered<NextUpController>() ? Get.find<NextUpController>() : null;

  static NextUpController get to => maybe ?? Get.put(NextUpController());

  static void onPushIfRegistered() => maybe?._onPush();

  static const Duration pushDebounce = Duration(milliseconds: 600);

  static String storageKey(String userId) => 'next_up_$userId';

  final OutingRepository? _repository;
  final DateTime Function() _clock;
  final NextUpTabs Function()? _tabs;
  final OutingBox _box;
  final String? Function()? userIdOf;

  final items = <NextUpItem>[].obs;
  final _folds = <String, bool>{}.obs;

  bool isFolded(String tripId, int at) => _folds[tripId] ?? at > 0;

  void toggleFold(String tripId, int at) => _folds[tripId] = !isFolded(tripId, at);

  NextUpFeed? _held;
  OutingRepository? _listened;
  Future<void>? _running;
  Timer? _debounce;
  final _workers = <Worker>[];
  String? _loadedFor;
  int _generation = 0;
  bool _again = false;
  bool _opened = false;

  OutingRepository get _repo => _repository ?? OutingRepository.instance;

  String? get _userId {
    final f = userIdOf;
    if (f != null) return f();
    return Get.isRegistered<AuthController>() ? Get.find<AuthController>().user.value?.id : null;
  }

  NextUpTabs get tabs => _tabs?.call() ?? (stays: TravelFind.staysOn, taxi: TravelFind.taxiOn);

  bool get _onExplore => !Get.isRegistered<AuthController>() || Get.find<AuthController>().tabIndex.value == AppTabs.home;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _listened = _repo;
    _listened!.changes.addListener(_onChange);
    _loadedFor = _userId;
    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      _workers.add(ever<int>(auth.tabIndex, (i) {
        if (i == AppTabs.home && _opened) unawaited(load());
      }));
      _workers.add(ever(auth.user, (_) => _onUser()));
    }
    for (final signal in [BuddyLive.homeCard, BuddyLive.sharedTrips, SocialLive.joinRequests]) {
      _workers.add(ever<int>(signal, (_) => _onPush()));
    }
  }

  @override
  void onClose() {
    _generation++;
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _listened?.changes.removeListener(_onChange);
    for (final w in _workers) {
      w.dispose();
    }
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !isClosed && _opened && _onExplore) unawaited(load());
  }

  void _onChange() {
    if (_opened && !isClosed) unawaited(load());
  }

  void _onPush() {
    if (!_opened || isClosed) return;
    _debounce?.cancel();
    _debounce = Timer(pushDebounce, () => unawaited(load()));
  }

  void _onUser() {
    final id = _userId;
    if (id == _loadedFor) return;
    final old = _loadedFor;
    if (old != null) _box.remove(storageKey(old)).ignore();
    _folds.clear();
    _loadedFor = id;
    _reset();
    if (id != null && _opened) unawaited(load());
  }

  // The running request belongs to what is dropped: its answer must not come back.
  void _reset() {
    _generation++;
    _running = null;
    _again = false;
    _show(null);
  }

  void _show(NextUpFeed? feed) {
    final changed = _held?.signature != feed?.signature;
    _held = feed;
    if (changed) items.assignAll(feed?.items ?? const <NextUpItem>[]);
  }

  void _paintSaved() {
    final id = _userId;
    if (_held != null || id == null) return;
    try {
      final raw = BuddyJson.mapOrNull(_box.read(storageKey(id)));
      if (raw != null) _show(NextUpFeed.fromJson(raw));
    } catch (_) {}
  }

  void _save(NextUpFeed feed) {
    final id = _userId, raw = feed.raw;
    if (id == null || raw == null) return;
    _box.write(storageKey(id), raw).ignore();
  }

  void _ageHeld() {
    final held = _held;
    final asOf = held?.asOf;
    if (held == null || asOf == null) return;
    final today = TripEnquiryRules.todayIst(_clock().toUtc());
    if (asOf.isBefore(today)) _show(held.on(today));
  }

  Future<void> load() {
    if (isClosed) return Future<void>.value();
    _opened = true;
    if (!TravellerGate.allowed) {
      _reset();
      return Future<void>.value();
    }
    _paintSaved();
    _ageHeld();
    final running = _running;
    if (running != null) {
      _again = true;
      return running;
    }
    final done = Completer<void>();
    _running = done.future;
    unawaited(_loop(_generation, done));
    return done.future;
  }

  Future<void> _loop(int generation, Completer<void> done) async {
    try {
      do {
        _again = false;
        try {
          final r = await NextUpRepository.read(_repo);
          if (generation != _generation) return;
          if (r case OutingOk<NextUpFeed>(:final value)) {
            _show(value);
            _save(value);
          }
        } catch (_) {
          if (generation != _generation) return;
        }
      } while (_again);
    } finally {
      if (generation == _generation) _running = null;
      done.complete();
    }
  }
}
