import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../config/app_tabs.dart';
import '../../config/offline_copy.dart';
import '../../controllers/auth_controller.dart';
import '../../controllers/location_controller.dart';
import '../../controllers/tab_config_controller.dart';
import '../../services/api_service.dart';
import '../../utils/dio_error_mapper.dart';
import '../buddy/shared/buddy_result.dart';
import '../explore/models/explore_models.dart';
import '../outings/data/outing_errors.dart';
import '../outings/data/outing_repository.dart';
import '../outings/models/outing_models.dart';
import '../outings/models/outing_places.dart';
import '../plan_limits/item_limit_models.dart';
import '../social/shared/data/social_me_api.dart';
import '../social/shared/social_me_controller.dart';
import 'nearby_rails.dart';

enum HappeningLoad { idle, loading, ready, failed, offline, locationRequired, unsupported }

/// What the tab body shows, in the order of EXPLORE_ARCH 9.4 (first match wins).
enum HappeningView { locationOff, unsupported, loading, noArea, failed, offline, content }

/// What's Happening home: own district (the district of the device point, answered by the server) or a teleported
/// city (Plus, session only).
class HappeningController extends GetxController {
  HappeningController({OutingRepository? repository, NearbyRailsRepository? rails, this.meApi = const SocialMeApi(), DateTime Function()? clock})
      : _repo = repository ?? OutingRepository.instance,
        _rails = rails ?? NearbyRailsRepository.instance,
        _clock = clock ?? DateTime.now;

  static HappeningController? get maybe => Get.isRegistered<HappeningController>() ? Get.find<HappeningController>() : null;

  static const int maxEvents = 10;
  static const Duration refreshGap = Duration(seconds: 60);

  final OutingRepository _repo;
  final NearbyRailsRepository _rails;
  final SocialMeApi meApi;
  final DateTime Function() _clock;

  final load = HappeningLoad.idle.obs;
  final district = Rxn<DistrictRef>();
  final teleportCity = Rxn<EventCityRef>();
  final events = <Outing>[].obs;
  final people = const NearPeople().obs;
  final taxis = const NearRail().obs;
  final stays = const NearRail().obs;
  final shown = false.obs;

  /// The server answered that the device point lies in no active district.
  final outside = false.obs;

  final scroll = ScrollController();

  /// Set by the screen: a 403 `PlusRequired` on a teleport (the teleport is already cleared).
  void Function(PlusRequiredData data)? onPlusRequired;

  final List<Worker> _workers = [];
  bool _opened = false;
  bool _synced = false;
  final _answered = false.obs;
  bool _resync = false;
  bool _reloadQueued = false;
  int _seq = 0;
  int _syncSeq = 0;
  DateTime? _lastGood;
  final _ownName = RxnString();
  (bool, bool)? _flags;
  (bool, bool)? _railTabs;
  ({String? districtId, GeoPoint? point})? _railArgs;

  bool get opened => _opened;

  LocationController? get _loc => Get.isRegistered<LocationController>() ? Get.find<LocationController>() : null;

  SocialMeController? get _me => SocialMeController.maybe;

  bool get travelModeOn => _me?.itemLimits.travelMode ?? false;

  bool get nearMeOn => _me?.itemLimits.nearMe ?? false;

  EventCityRef? get ownCity => _me?.eventCity;

  bool get locationOff {
    final l = _loc;
    return l != null && (!l.gpsEnabled.value || !l.locationPermissionGranted.value);
  }

  bool get areaUnsupported => (_loc?.districtUnavailable.value ?? false) || outside.value;

  bool get deviceOffline => _loc?.isOffline.value ?? false;

  GeoPoint? get devicePoint {
    final at = _loc?.userLocation.value;
    return at == null ? null : GeoPoint(latitude: at.latitude, longitude: at.longitude);
  }

  bool get hasCopy => events.isNotEmpty || people.value.items.isNotEmpty || people.value.lockedCount > 0;

  bool get teleported => teleportCity.value != null;

  /// Header place: the shown district, else the own district of the server; the GPS district only before the
  /// first server answer (never while teleported).
  String? get placeName {
    final picked = teleportCity.value;
    if (picked != null) return picked.name;
    final d = district.value?.name;
    if (d != null && d.isNotEmpty) return d;
    final own = _ownName.value ?? (_answered.value ? null : _loc?.selectedDistrict.value?.name);
    return own == null || own.isEmpty ? null : own;
  }

  HappeningView get view {
    final tele = teleported;
    if (!tele && locationOff) return HappeningView.locationOff;
    if (!tele && areaUnsupported) return HappeningView.unsupported;
    final st = load.value;
    if (st == HappeningLoad.locationRequired) return HappeningView.noArea;
    if (!shown.value) {
      if (st == HappeningLoad.failed) return HappeningView.failed;
      if (st == HappeningLoad.offline) return HappeningView.offline;
      return HappeningView.loading;
    }
    return HappeningView.content;
  }

  bool get showOfflineBanner => shown.value && hasCopy && (load.value == HappeningLoad.offline || deviceOffline);

  bool get showTeleport => switch (view) {
        HappeningView.locationOff || HappeningView.unsupported || HappeningView.noArea || HappeningView.content => true,
        _ => false,
      };

  /// First visit: the event city is synced once with a fresh device point, then the home loads.
  Future<void> open() async {
    if (_opened) return;
    _opened = true;
    _watch();
    await _syncCity();
    await reload();
  }

  void _watch() {
    final l = _loc;
    if (l != null) {
      _workers.addAll([
        ever<bool>(l.gpsEnabled, (_) => _queueReload()),
        ever<bool>(l.locationPermissionGranted, (_) => _queueReload()),
        ever(l.selectedDistrict, (_) => _queueReload(resync: true)),
        ever<bool>(l.districtUnavailable, (_) => _queueReload(resync: true)),
      ]);
    }
    final me = _me;
    if (me != null) {
      _flags = (nearMeOn, travelModeOn);
      _workers.add(ever(me.me, (_) => onLimitsChanged()));
    }
    if (Get.isRegistered<TabConfigController>()) {
      _railTabs = _railTabsOff;
      _workers.add(ever<int>(TabConfigController.to.version, (_) => _onTabsChanged()));
    }
    if (Get.isRegistered<AuthController>()) {
      _workers.add(ever<int>(Get.find<AuthController>().tabIndex, (i) {
        if (i == AppTabs.happening) onTabShown();
      }));
    }
  }

  /// A Plus purchase (or its end) changes what the server answers: reload when nearMe / travelMode flip.
  void onLimitsChanged() {
    final now = (nearMeOn, travelModeOn);
    if (now == _flags) return;
    _flags = now;
    if (_opened) unawaited(reload(force: true));
  }

  (bool, bool) get _railTabsOff => (_tabOff(NearKind.taxi), _tabOff(NearKind.stay));

  void _onTabsChanged() {
    final now = _railTabsOff;
    if (now == _railTabs) return;
    _railTabs = now;
    unawaited(_loadRails(_seq));
  }

  /// Re-entry: refresh when the last good load is older than [refreshGap].
  void onTabShown() {
    if (!_opened) return;
    final last = _lastGood;
    if (last != null && _clock().difference(last) < refreshGap) return;
    unawaited(reload(force: true));
  }

  /// [resync] = the GPS district moved: the server resolves the own district again.
  void _queueReload({bool resync = false}) {
    if (!_opened) return;
    if (resync) _resync = true;
    if (_reloadQueued) return;
    _reloadQueued = true;
    scheduleMicrotask(() async {
      _reloadQueued = false;
      if (isClosed) return;
      final moved = _resync;
      if (moved) {
        _resync = false;
        _synced = false;
        outside.value = false;
      }
      await _syncCity();
      await reload(force: moved);
    });
  }

  /// Sends the device point once; the server answers the own district. A failed call is tried again at the next sync.
  Future<void> _syncCity() async {
    if (_synced) return;
    final point = devicePoint;
    final l = _loc;
    if (point == null || locationOff || (l?.districtUnavailable.value ?? false)) return;
    _synced = true;
    final seq = ++_syncSeq;
    final r = await meApi.setEventCity(point);
    if (isClosed || seq != _syncSeq) return;
    switch (r) {
      case BuddyOk<EventCityResult>(:final value):
        final city = value.eventCity;
        if (city != null && city.key != ownCity?.key) _me?.applyEventCity(city);
        _answered.value = true;
        _ownName.value = value.inDistrict ? value.district?.name : null;
        outside.value = !value.inDistrict;
      default:
        _synced = false;
    }
  }

  /// Pull-to-refresh: forced; from the location block and the area block the sync runs again.
  Future<void> pullRefresh() async {
    if (load.value == HappeningLoad.locationRequired || outside.value || !_synced) {
      _synced = false;
      await _syncCity();
    }
    await reload(force: true);
  }

  Future<void> reload({bool force = false}) async {
    final seq = ++_seq;
    final tele = teleportCity.value;
    if (tele == null && locationOff) {
      load.value = HappeningLoad.idle;
      return;
    }
    if (tele == null && areaUnsupported) {
      load.value = HappeningLoad.unsupported;
      return;
    }
    load.value = HappeningLoad.loading;
    final r = await _repo.happening(cityKey: tele?.key, force: force);
    if (seq != _seq || isClosed) return;
    HappeningHome? home;
    switch (r) {
      case OutingOk<HappeningHome>(:final value):
        _apply(value);
        _lastGood = _clock();
        load.value = HappeningLoad.ready;
        home = value;
      case OutingErr<HappeningHome>(:final failure):
        _fail(failure, tele);
    }
    _syncCopy();
    if (home == null) return;
    _railArgs = (districtId: home.district?.id, point: tele == null && home.own ? devicePoint : null);
    await _loadRails(seq);
  }

  Future<void> _loadRails(int seq) async {
    final args = _railArgs;
    if (args == null) return;
    await Future.wait([
      _loadRail(NearKind.taxi, taxis, args.districtId, args.point, seq),
      _loadRail(NearKind.stay, stays, args.districtId, args.point, seq),
    ]);
  }

  Future<void> _loadRail(NearKind kind, Rx<NearRail> rail, String? districtId, GeoPoint? point, int seq) async {
    if (_tabOff(kind)) {
      rail.value = const NearRail(state: NearRailState.hidden);
      return;
    }
    if (districtId == null) {
      rail.value = const NearRail(state: NearRailState.ready);
      return;
    }
    final query = '$districtId|${point == null ? 'browse' : 'feed'}';
    if (rail.value.query != query) rail.value = NearRail(query: query);
    try {
      final items = await _rails.load(kind, districtId: districtId, point: point);
      if (seq != _seq || isClosed || rail.value.query != query) return;
      rail.value = NearRail(state: NearRailState.ready, items: items, query: query);
    } catch (e) {
      if (seq != _seq || isClosed || rail.value.query != query) return;
      if (DioErrorMapper.errorType(e) == ApiService.tabInactiveType) {
        rail.value = NearRail(state: NearRailState.hidden, query: query);
      } else if (rail.value.items.isEmpty) {
        rail.value = NearRail(state: NearRailState.failed, query: query);
      }
    }
  }

  bool _tabOff(NearKind kind) {
    if (!Get.isRegistered<TabConfigController>()) return false;
    final tabs = TabConfigController.to;
    return !(kind == NearKind.taxi ? tabs.isTaxiActive : tabs.isStaysActive);
  }

  void _apply(HappeningHome h) {
    district.value = h.district;
    if (h.own && h.district != null) _ownName.value = h.district!.name;
    people.value = h.people;
    events.assignAll(h.events.items.take(maxEvents));
    shown.value = true;
  }

  void _fail(OutingFailure f, EventCityRef? tele) {
    if (f is OutingPlusRequired && tele != null) {
      teleportCity.value = null;
      _clear();
      load.value = HappeningLoad.idle;
      onPlusRequired?.call(f.data);
      unawaited(reload());
      return;
    }
    if (f is OutingPlaceRefused && f.type == OutingErrorTypes.locationRequired) {
      _clear();
      _synced = false;
      load.value = HappeningLoad.locationRequired;
      return;
    }
    if (f is OutingOffline) {
      load.value = HappeningLoad.offline;
      return;
    }
    load.value = shown.value && f is OutingRateLimited ? HappeningLoad.ready : HappeningLoad.failed;
  }

  void _clear() {
    district.value = null;
    people.value = const NearPeople();
    events.clear();
    _railArgs = null;
    taxis.value = const NearRail();
    stays.value = const NearRail();
    shown.value = false;
  }

  void _syncCopy() => OfflineCopy.set(AppTabs.happening, hasCopy);

  /// Plus Teleport: another city's district for this session; picking the own city clears it.
  Future<void> teleport(EventCityRef city) async {
    final own = ownCity;
    final next = own != null && city.key == own.key ? null : city;
    if (next?.key == teleportCity.value?.key) return;
    teleportCity.value = next;
    _clear();
    _syncCopy();
    await reload();
  }

  Future<void> backToMyCity() async {
    if (!teleported) return;
    teleportCity.value = null;
    _clear();
    _syncCopy();
    await reload();
  }

  void scrollToTop() {
    if (!scroll.hasClients) return;
    scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    _workers.clear();
    OfflineCopy.set(AppTabs.happening, false);
    scroll.dispose();
    super.onClose();
  }
}
