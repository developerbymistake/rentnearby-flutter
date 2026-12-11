import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../config/app_constants.dart';
import '../models/city_model.dart';
import '../models/location_context.dart';
import '../repositories/locations_repository.dart';
import '../services/api_service.dart';
import '../utils/city_pick.dart';

/// Result shape for the GPS-flow resolver ([LocationController._loadContext])
/// — deliberately distinct from the public [LocationContext] (which also
/// carries the full district's city list, irrelevant to GPS callers).
class _LoadContextResult {
  final DistrictModel district;
  final CityModel? nearestCity;
  final double lat;
  final double lng;
  const _LoadContextResult({required this.district, this.nearestCity, required this.lat, required this.lng});
}

// cityResolved: the server matched the reverse-geocoded City/Town, not the nearest-row fallback.
class _FetchedContext extends LocationContext {
  final bool cityResolved;
  const _FetchedContext({
    required super.district,
    super.nearestCity,
    super.citiesInDistrict,
    super.address,
    required this.cityResolved,
  });
}

class LocationController extends GetxController {
  // Public reactive state observed by explore screens and MainScreen
  final userLocation        = Rxn<LatLng>();
  final locationLoading     = true.obs;
  final selectedDistrict    = Rxn<DistrictModel>();
  final autoCity            = Rxn<CityModel>();
  final nearbyCities        = <CityModel>[].obs;
  final districtUnavailable = false.obs;
  final gpsEnabled               = true.obs;
  final locationPermissionGranted = true.obs;
  // False until the device has answered once: the two flags above are only placeholders until then.
  final accessChecked = false.obs;
  // The system no longer shows the permission dialog: only the app settings can grant it.
  final permissionBlocked = false.obs;
  final isOffline                = false.obs;
  // Incremented each time a fresh GPS position is obtained — explore screens
  // watch this to fit camera and reload data without depending on locationLoading.
  final locationRefreshedTrigger = 0.obs;
  // Incremented only when refreshOnResume() actually re-fetches GPS (i.e. the
  // app was genuinely backgrounded long enough, or a manual "Check Again") —
  // Stay/Taxi setup watch this specifically to know when it's safe to override
  // a manually-placed pin, as opposed to any userLocation change in general
  // (cold-start's second high-accuracy fix, a GPS on/off toggle) which should
  // never move a pin the user already placed.
  final resumeLocationRefreshedTrigger = 0.obs;

  // ── Manual district/city browsing (district-switch feature) ────────────────
  // A user-initiated, TEMPORARY override for exploring a district other than
  // their real one. Deliberately kept separate from `selectedDistrict`/
  // `autoCity` above — it must never be read by listing creation or by the
  // district-banner/notification-topic logic, both of which must always stay
  // tied to the user's real, GPS-resolved district. It is in-memory only and
  // is never persisted to disk: it resets on cold start and on a resume after
  // a real background trip or forced refresh (see `refreshOnResume()`).
  final browsingDistrict = Rxn<DistrictModel>();
  final browsingCity     = Rxn<CityModel>();

  // The real town/city of the GPS fix (reverse geocoded), for place names the traveller sees.
  final gpsCity         = Rxn<CityModel>();
  final gpsCityDistrict = Rxn<DistrictModel>();

  CityModel? get gpsCityOrNearest => gpsCity.value ?? autoCity.value;

  // ── Location-search feature — precise pin, fully shared (like browsing
  // above) so every screen always shows the exact same searched spot, not
  // just the same district. See setBrowsing()/resetBrowsing() for why the
  // pin's lifecycle is tied to theirs, and beginSearchOverride()/
  // endSearchOverride() for the session API the search UI actually uses.
  final searchPinOverride = Rxn<LatLng>();
  final searchPinLabel    = Rxn<String>();
  final searchResolving   = false.obs;

  int _searchGeneration = 0;
  DistrictModel? _preSearchSnapshotDistrict;
  CityModel?     _preSearchSnapshotCity;
  bool           _hasPreSearchSnapshot = false;

  /// Fires once, AFTER every field above has settled to its final value, for
  /// every browsing/search transition (setBrowsing/resetBrowsing/
  /// beginSearchOverride/endSearchOverride). Listeners that need a fully
  /// consistent read of effectiveDistrict/effectiveCity/effectiveSearchCenter
  /// (e.g. moving a map camera) should watch this instead of any single field
  /// above — reacting to e.g. browsingCity alone can observe searchPinOverride
  /// still holding its PREVIOUS value mid-transition, since `.trigger()`
  /// notifies synchronously and related fields update one at a time.
  final locationSelectionChanged = 0.obs;

  /// The district whose listings should currently be shown: the browsed one
  /// if the user is temporarily exploring elsewhere, otherwise the real one.
  DistrictModel? get effectiveDistrict => browsingDistrict.value ?? selectedDistrict.value;

  /// The city paired with [effectiveDistrict] — browsed city if the user is
  /// exploring elsewhere, otherwise the GPS-nearest city in the real district.
  /// Callers should treat this as a soft ranking hint, never a hard filter —
  /// District is the only real visibility boundary (see the district-gating
  /// comments on GetNearbyAsync).
  CityModel? get effectiveCity => browsingCity.value ?? autoCity.value;

  /// True whenever MainScreen would currently be showing one of its full-screen
  /// gates (offline / GPS-disabled / district-unavailable) — the same formula
  /// MainScreen.build() computes inline; read this getter instead of
  /// re-deriving it so the formula exists in exactly one place.
  bool get hasActiveGate => isOffline.value || !accessOk || districtUnavailable.value;

  bool get accessOk => gpsEnabled.value && locationPermissionGranted.value;

  /// Map/radius center for the explore screens: precise search pin (if any)
  /// > browsed city's stored coordinate > live GPS > GPS-nearest city >
  /// hardcoded last-resort fallback. Shared by Stay and Taxi — moved
  /// here (from being duplicated per-screen) so all screens always agree on
  /// exactly the same point, not just the same district.
  LatLng get effectiveSearchCenter {
    final pin = searchPinOverride.value;
    if (pin != null) return pin;
    final city = browsingCity.value;
    if (city?.latitude != null && city?.longitude != null) {
      return LatLng(city!.latitude!, city.longitude!);
    }
    final loc = userLocation.value;
    if (loc != null) return loc;
    final auto = autoCity.value;
    if (auto?.latitude != null && auto?.longitude != null) {
      return LatLng(auto!.latitude!, auto.longitude!);
    }
    return const LatLng(AppConstants.fallbackLat, AppConstants.fallbackLng);
  }

  final _locationsRepo = LocationsRepository();
  List<DistrictModel> _allDistricts = [];

  /// Applies browsingDistrict/browsingCity/searchPinOverride/searchPinLabel
  /// together — the single place these four fields are ever triggered, so
  /// every public method below produces the exact same field-by-field
  /// sequence. Uses `.trigger()`, not `.value =`, so `ever(...)` listeners on
  /// any individual field always fire on every call — including when the
  /// newly-resolved data is logically the same as what's already set (e.g.
  /// two searches inside the same city in a row). Relying on
  /// `DistrictModel`/`CityModel`'s default identity `==` to guarantee that
  /// two calls with "the same" data always produced distinct instances was
  /// fragile; `trigger()` makes the always-notify behavior explicit.
  void _applyBrowsingState({DistrictModel? district, CityModel? city, LatLng? pin, String? label}) {
    browsingDistrict.trigger(district);
    browsingCity.trigger(city);
    searchPinOverride.trigger(pin);
    searchPinLabel.trigger(label);
  }

  /// Sets both the browsed district and the specific city within it the user
  /// picked. Both are required together — there is no "current position"
  /// concept for a district the user isn't physically in.
  ///
  /// Also bumps the search generation and clears any precise search pin: a
  /// manual city-switch (the only caller of this method directly —
  /// `LocationSwitchSheet`) is a deliberate, coarse action that must
  /// supersede/discard any leftover precise search pin, and must invalidate
  /// any location-search resolve that might still be in flight (each bottom
  /// tab is its own nested Navigator kept mounted by an IndexedStack, so a
  /// city-switch on one tab can genuinely race a still-resolving search
  /// started on the other — see `beginSearchResolve`/`isCurrentSearchGeneration`).
  void setBrowsing(DistrictModel district, CityModel city) {
    _searchGeneration++;
    searchResolving.value = false;
    _applyBrowsingState(district: district, city: city);
    locationSelectionChanged.value++;
  }

  /// Discards any in-progress manual browsing and returns to the real district.
  /// Same generation-bump/pin-clearing reasoning as [setBrowsing] above.
  void resetBrowsing() {
    _searchGeneration++;
    searchResolving.value = false;
    _applyBrowsingState();
    _hasPreSearchSnapshot = false;
    _preSearchSnapshotDistrict = null;
    _preSearchSnapshotCity = null;
    locationSelectionChanged.value++;
  }

  // ── Location-search session API ─────────────────────────────────────────
  // Used by the Nearby place search and shared links — kept here so all
  // screens share one session, one snapshot, and one generation counter,
  // rather than each screen tracking its own (which would let cancelling
  // from one screen fail to restore a manual browse made from the other).

  /// Marks a search resolve in-flight and returns an opaque token. Callers
  /// should check [isCurrentSearchGeneration] after their `await` before
  /// applying anything — see [beginSearchOverride].
  int beginSearchResolve() {
    searchResolving.value = true;
    return ++_searchGeneration;
  }

  /// True if [token] (from [beginSearchResolve]) is still the most recent
  /// attempt — false if superseded by a newer search, a manual city-switch,
  /// a recenter, or an app resume while this one was in flight.
  bool isCurrentSearchGeneration(int token) => token == _searchGeneration;

  /// Applies a successfully-resolved search pick. Captures the pre-search
  /// snapshot only if one isn't already in progress — guards a rapid
  /// re-search from re-capturing a mid-search state as if it were original
  /// (structurally shouldn't happen given the toggle button gates a new
  /// search behind cancelling the active one first, but kept defensive).
  void beginSearchOverride(
      DistrictModel district, CityModel city, LatLng pin, String label) {
    if (!_hasPreSearchSnapshot) {
      _preSearchSnapshotDistrict = browsingDistrict.value;
      _preSearchSnapshotCity = browsingCity.value;
      _hasPreSearchSnapshot = true;
    }
    _searchGeneration++;
    searchResolving.value = false;
    // One call, straight to the final pin — searchPinOverride is never
    // observably null mid-transition the way it would be if this went
    // through setBrowsing() (which always clears the pin) and then set the
    // real pin as a separate, later step.
    _applyBrowsingState(district: district, city: city, pin: pin, label: label);
    locationSelectionChanged.value++;
  }

  /// Cancels the active search, restoring whatever was truly active before
  /// ANY tab's search began — controller-level, so cancelling from either
  /// screen is correct even if the OTHER screen initiated the search.
  void endSearchOverride() {
    if (_hasPreSearchSnapshot) {
      final d = _preSearchSnapshotDistrict;
      final c = _preSearchSnapshotCity;
      _hasPreSearchSnapshot = false;
      _preSearchSnapshotDistrict = null;
      _preSearchSnapshotCity = null;
      _searchGeneration++;
      searchResolving.value = false;
      if (d != null && c != null) {
        _applyBrowsingState(district: d, city: c);
      } else {
        _applyBrowsingState();
      }
    } else {
      // Defensive only — the UI only allows cancel while isSearchActive.
      _searchGeneration++;
      searchResolving.value = false;
      searchPinOverride.trigger(null);
      searchPinLabel.trigger(null);
    }
    locationSelectionChanged.value++;
  }

  /// All districts (active + inactive), for the "change district" list.
  /// Cached by [LocationsRepository] — cheap to call repeatedly.
  Future<List<DistrictModel>> loadAllDistricts({bool forceRefresh = false}) async {
    _allDistricts = await _locationsRepo.getAllDistricts(forceRefresh: forceRefresh);
    return _allDistricts;
  }

  /// Unique state names derived from the last-loaded district list.
  /// Call [loadAllDistricts] first.
  List<String> get browsableStates => _locationsRepo.statesFrom(_allDistricts);

  Future<List<CityModel>> loadCitiesForDistrict(String districtId, {bool forceRefresh = false}) =>
      _locationsRepo.getCitiesForDistrict(districtId, forceRefresh: forceRefresh);

  // Private guards
  int  _loadContextVersion = 0;
  int  _contextRequest     = 0;
  int  _contextAnswered    = 0;
  bool _autoLoading        = false;
  bool _refreshing         = false;
  bool _initRunning        = false;
  bool _pendingResumeRefresh = false;
  DateTime? _pausedAt;
  static const _minBackgroundForRefresh = Duration(minutes: 2);
  StreamSubscription<ServiceStatus>? _serviceStatusSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _gpsCityWanted = false;
  String? _gpsCityAnchor;
  int _gpsCityVersion = 0;
  Future<CityModel?>? _gpsCityFlight;
  Worker? _gpsCityWorker;
  Worker? _gpsCityLocWorker;
  bool _gpsCityNeedsFix = false;

  @override
  void onInit() {
    super.onInit();
    _setupServiceStream();
    _setupConnectivity();
    unawaited(readAccess());
    _initLocation();
  }

  @override
  void onClose() {
    _serviceStatusSub?.cancel();
    _connectivitySub?.cancel();
    _gpsCityWorker?.dispose();
    _gpsCityLocWorker?.dispose();
    super.onClose();
  }

  Future<CityModel?> ensureGpsCity() {
    _gpsCityWanted = true;
    _gpsCityWorker ??= ever<CityModel?>(autoCity, _onAutoCityForGps);
    _gpsCityLocWorker ??= ever<LatLng?>(userLocation, _onUserLocationForGps);
    final have = gpsCity.value;
    if (have != null && _gpsCityAnchor == autoCity.value?.id) return Future.value(have);
    return _gpsCityFlight ?? _startGpsCityResolve();
  }

  void _onAutoCityForGps(CityModel? next) {
    if (!_gpsCityWanted || next == null || next.id == _gpsCityAnchor) return;
    final d = gpsCityDistrict.value;
    if (d != null && d.id != next.districtId) {
      gpsCity.value = null;
      gpsCityDistrict.value = null;
      _gpsCityAnchor = null;
    }
    unawaited(_startGpsCityResolve());
  }

  // Retry only a resolve that was skipped for want of a GPS fix, not one the server answered.
  void _onUserLocationForGps(LatLng? at) {
    if (!_gpsCityWanted || at == null || !_gpsCityNeedsFix || _gpsCityFlight != null) return;
    unawaited(_startGpsCityResolve());
  }

  Future<CityModel?> _startGpsCityResolve() {
    final f = _resolveGpsCity();
    _gpsCityFlight = f;
    f.then((_) {
      if (identical(_gpsCityFlight, f)) _gpsCityFlight = null;
    });
    return f;
  }

  Future<CityModel?> _resolveGpsCity() async {
    final at = userLocation.value;
    final anchor = autoCity.value?.id;
    if (at == null || anchor == null) {
      _gpsCityNeedsFix = true;
      return null;
    }
    _gpsCityNeedsFix = false;
    final my = ++_gpsCityVersion;
    try {
      final ctx = await _fetchLocationContext(at.latitude, at.longitude, includeAddress: true);
      if (my != _gpsCityVersion) return gpsCity.value;
      final city = ctx.nearestCity;
      if (city == null || ctx is! _FetchedContext || !ctx.cityResolved) return null;
      gpsCityDistrict.value = ctx.district;
      _gpsCityAnchor = anchor;
      gpsCity.value = city;
      return city;
    } catch (_) {
      return null;
    }
  }

  // ── GPS service stream (one subscription for the entire app) ───────────────

  void _setupServiceStream() {
    _serviceStatusSub = Geolocator.getServiceStatusStream().listen((status) {
      gpsEnabled.value = (status == ServiceStatus.enabled);
      if (status == ServiceStatus.enabled) {
        if (userLocation.value != null) {
          // Already have a location from before GPS was off.
          // Fire the trigger immediately so screens reposition at once,
          // then quietly fetch a fresh fix in the background.
          locationRefreshedTrigger.value++;
          _refreshLocation();
        } else if (!locationLoading.value && !_initRunning) {
          // No location at all (fresh install or permission just granted).
          locationLoading.value = true;
          _initLocation();
        }
      } else {
        // Keep userLocation at its last-known value — never clear it on GPS off.
        locationLoading.value = false;
      }
    });
  }

  // ── Background location refresh (GPS came back, we already had a position) ──

  Future<void> _refreshLocation() async {
    if (_refreshing || _initRunning) return;
    _refreshing = true;
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      userLocation.value = LatLng(pos.latitude, pos.longitude);
      // Do NOT fire locationRefreshedTrigger here — it already fired immediately
      // when GPS turned on (_setupServiceStream). A second trigger would cause a
      // second API call and a visible pin-flash on screen.
      // _userLocationWorker handles the dot + circle update automatically.
      // If the user moved to a new district, _locationWorker fires the data reload.
      final myVersion = ++_loadContextVersion;
      final ctx = await _loadContext(pos.latitude, pos.longitude);
      if (ctx == null) return;
      if (myVersion != _loadContextVersion) return;
      _applyGpsContext(ctx);
    } catch (_) {
    } finally {
      _refreshing = false;
      if (_pendingResumeRefresh) {
        _pendingResumeRefresh = false;
        unawaited(refreshOnResume(force: true));
      }
    }
  }

  // ── Connectivity stream (one subscription for the entire app) ──────────────

  void _setupConnectivity() {
    Connectivity().checkConnectivity().then((results) {
      isOffline.value = results.every((r) => r == ConnectivityResult.none);
    });
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      isOffline.value = results.every((r) => r == ConnectivityResult.none);
    });
  }

  // ── GPS recheck (called by GPS gate "Check Again" button) ──────────────────

  Future<void> recheckGps() => syncAccess();

  Future<void> recheckLocationPermission() => syncAccess();

  // A phone that never answers must still end in the gate and its buttons, not in a dead screen.
  static const _accessAnswerWait = Duration(seconds: 5);

  /// Reads GPS and permission from the device, never prompts.
  Future<void> readAccess() async {
    try {
      final service = await Geolocator.isLocationServiceEnabled().timeout(_accessAnswerWait);
      final permission = await Geolocator.checkPermission().timeout(_accessAnswerWait);
      final granted = permission == LocationPermission.always || permission == LocationPermission.whileInUse;
      if (granted) permissionBlocked.value = false;
      gpsEnabled.value = service;
      locationPermissionGranted.value = granted;
    } catch (_) {
      // No first answer is no access: the gate shows and "Check Again" asks once more.
      if (!accessChecked.value) locationPermissionGranted.value = false;
    } finally {
      accessChecked.value = true;
    }
  }

  /// [readAccess], then fetches the position if access just came back or none was ever got.
  Future<void> syncAccess() async {
    final had = accessOk;
    await readAccess();
    if (!accessOk || _initRunning) return;
    if (userLocation.value == null) {
      locationLoading.value = true;
      await _initLocation();
    } else if (!had) {
      locationRefreshedTrigger.value++;
      await _refreshLocation();
    }
  }

  /// The gate's permission button.
  Future<void> requestAccess() async {
    try {
      final permission = await Geolocator.requestPermission();
      permissionBlocked.value = permission == LocationPermission.deniedForever;
      if (permissionBlocked.value) await Geolocator.openAppSettings();
    } catch (_) {}
    await syncAccess();
  }

  void loadAreaIfMissing() => _tryAutoLoad();

  // ── Location initialization ────────────────────────────────────────────────

  Future<void> _initLocation() async {
    if (_initRunning) return;
    _initRunning = true;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      gpsEnabled.value = serviceEnabled;
      if (!serviceEnabled) {
        locationLoading.value = false;
        _tryAutoLoad();
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // Locked from here: the answer may never come back (another request already open).
        locationPermissionGranted.value = false;
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          locationPermissionGranted.value = false;
          locationLoading.value = false;
          _tryAutoLoad();
          return;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        permissionBlocked.value = true;
        locationPermissionGranted.value = false;
        locationLoading.value = false;
        _tryAutoLoad();
        return;
      }
      locationPermissionGranted.value = true;

      // Last-known fix renders the map immediately without waiting for GPS.
      final lastKnown = await Geolocator.getLastKnownPosition();
      final firedTriggerForLastKnown = lastKnown != null;
      if (lastKnown != null) {
        userLocation.value = LatLng(lastKnown.latitude, lastKnown.longitude);
        // Fire trigger immediately — shimmer hides and camera fits at once.
        locationRefreshedTrigger.value++;
      }
      locationLoading.value = false;
      _tryAutoLoad();

      // High-accuracy fix — refines position after last-known render.
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      userLocation.value = LatLng(pos.latitude, pos.longitude);
      // Only fire the trigger here if the last-known fix never fired it —
      // otherwise this is a silent refinement of a position the UI already
      // reacted to: userLocation.value still updates the user's dot (via
      // _userLocationWorker), but re-firing the trigger would fit the camera
      // and hide/reshow the pin overlay a second time for no visible reason
      // (same reasoning as _refreshLocation() below, which never double-fires).
      if (!firedTriggerForLastKnown) {
        locationRefreshedTrigger.value++;
      }

      // Version-controlled context update cancels any stale response.
      final myVersion = ++_loadContextVersion;
      final ctx = await _loadContext(pos.latitude, pos.longitude);
      if (ctx == null) return;
      if (myVersion != _loadContextVersion) return;
      _applyGpsContext(ctx);
    } catch (_) {
      locationLoading.value = false;
      _tryAutoLoad();
    } finally {
      _initRunning = false;
    }
  }

  void _tryAutoLoad() {
    if (selectedDistrict.value != null) return;
    if (locationLoading.value) return;
    if (_autoLoading) return;
    _autoLoad();
  }

  Future<void> _autoLoad() async {
    final loc = userLocation.value;
    if (loc == null) return;
    _autoLoading = true;
    try {
      // The first answer is shown even while the high-accuracy refine is still in flight.
      ++_loadContextVersion;
      final ctx = await _loadContext(loc.latitude, loc.longitude);
      if (ctx == null) return;
      autoCity.value = ctx.nearestCity;
      selectedDistrict.value = ctx.district;  // fires screen worker after autoCity is set
    } finally {
      _autoLoading = false;
    }
  }

  // ── Context API ────────────────────────────────────────────────────────────

  /// Pure coordinate → district/city resolver: one network call, no side
  /// effects on any controller state. Throws [DistrictNotFoundException] on a
  /// confirmed 404 (point outside every active district's boundary);
  /// rethrows anything else (network/parse failures) as-is.
  Future<LocationContext> _fetchLocationContext(double lat, double lng,
      {bool includeAddress = false}) async {
    try {
      final res = await ApiService.get(
        '/locations/context',
        params: {
          'lat': lat,
          'lng': lng,
          if (includeAddress) 'includeAddress': true,
        },
      );
      final data = res['data'];
      final district =
          DistrictModel.fromJson(data['district'] as Map<String, dynamic>);
      final cities = (data['cities'] as List)
          .map((e) => CityModel.fromJson(e as Map<String, dynamic>))
          .toList();
      final nearestCityId = data['nearestCityId'] as String?;
      final nearestCity = nearestCityId != null
          ? cities.firstWhereOrNull((c) => c.id == nearestCityId)
          : cities.firstOrNull;
      return _FetchedContext(
          district: district,
          nearestCity: nearestCity,
          citiesInDistrict: cities,
          address: data['address'] as String?,
          cityResolved: data['cityResolved'] == true);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) throw const DistrictNotFoundException();
      rethrow;
    }
  }

  /// GPS-flow resolver: wraps [_fetchLocationContext] and additionally
  /// updates [nearbyCities]/[districtUnavailable] — state that is
  /// semantically tied to the user's REAL, GPS-resolved position (used by the
  /// "nearby cities" rail and the district-unavailable banner). Used only by
  /// the GPS-driven flows below (`_initLocation`, `_autoLoad`,
  /// `_refreshLocation`, `refreshOnResume`).
  Future<_LoadContextResult?> _loadContext(double lat, double lng) async {
    final request = ++_contextRequest;
    // An answer older than one already received never overwrites it.
    bool outdated() {
      if (request < _contextAnswered) return true;
      _contextAnswered = request;
      return false;
    }

    try {
      final ctx = await _fetchLocationContext(lat, lng);
      if (outdated()) return null;
      nearbyCities.value = ctx.citiesInDistrict;
      districtUnavailable.value = false;
      return _LoadContextResult(district: ctx.district, nearestCity: ctx.nearestCity, lat: lat, lng: lng);
    } on DistrictNotFoundException {
      if (outdated()) return null;
      districtUnavailable.value = true;
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Side-effect-free coordinate → district/city resolver, for one-off point
  /// lookups (currently: location search). Unlike [_loadContext] (GPS flows),
  /// this deliberately does NOT touch [nearbyCities] or [districtUnavailable]:
  /// those two are semantically tied to the user's REAL, GPS-resolved
  /// position and district-service-area banner — they must never be
  /// overwritten by a resolve for an arbitrary searched point that may be in
  /// a completely different (and possibly unserviceable) district than the
  /// user's real one.
  ///
  /// Throws [DistrictNotFoundException] on a confirmed 404 (point outside
  /// every active district). Any other failure (network/timeout/parse)
  /// propagates as-is — callers should catch broadly for a generic error and
  /// catch [DistrictNotFoundException] specifically for a precise
  /// "not serviceable here" message.
  Future<LocationContext> resolveDistrictAt(double lat, double lng,
          {bool includeAddress = false}) =>
      _fetchLocationContext(lat, lng, includeAddress: includeAddress);

  // Applies a freshly-resolved district/city, then bumps
  // resumeLocationRefreshedTrigger — kept as one function, not two loose
  // statements at the refreshOnResume() call site, specifically so the
  // district/city can never end up set AFTER the trigger fires: Stay/Taxi
  // setup's resume-worker reads selectedDistrict/autoCity straight off
  // this controller instead of re-resolving the same coordinates itself
  // (avoiding a duplicate /locations/context hit), which only stays correct
  // if those fields are already current by the time the trigger fires.
  void _publishResolvedContext(_LoadContextResult ctx) {
    _applyGpsContext(ctx);
    resumeLocationRefreshedTrigger.value++;
  }

  // District changes reload screens; within the same district only the GPS city moves.
  void _applyGpsContext(_LoadContextResult ctx) {
    if (selectedDistrict.value == null ||
        selectedDistrict.value!.id != ctx.district.id) {
      autoCity.value = ctx.nearestCity;
      selectedDistrict.value = ctx.district;  // fires screen worker after autoCity is set
      return;
    }
    final next = CityPick.next(autoCity.value, ctx.nearestCity, ctx.lat, ctx.lng);
    if (next?.id != autoCity.value?.id) autoCity.value = next;
  }

  // ── Pause/resume handlers (called from MainScreen on every lifecycle change) ──

  // Stamps when the app actually left the foreground, so refreshOnResume()
  // can tell a genuine background trip (possible travel) apart from a quick
  // round trip (e.g. the camera/gallery picker during Stay/Taxi setup) that
  // shouldn't cost a GPS fix + network call every time.
  void appPaused() {
    _pausedAt = DateTime.now();
  }

  // Consumes _pausedAt unconditionally (so a stale timestamp can never leak
  // into a later, unrelated resume) and decides in one place whether the
  // GPS/network round trip below is worth it: a null _pausedAt (no genuine
  // paused state was ever recorded — e.g. an inactive-only lifecycle blip
  // with no real backgrounding) or a too-recent one both skip, same as each
  // other; only a confirmed real background trip of at least
  // _minBackgroundForRefresh should ever pass. force: true (a user-visible
  // retry tap) always bypasses this — silently no-op-ing a tap the user can
  // see would look broken.
  bool _shouldSkipResumeRefresh(bool force) {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (force) return false;
    return pausedAt == null ||
        DateTime.now().difference(pausedAt) < _minBackgroundForRefresh;
  }

  // Uses checkPermission() only — never requestPermission() — so a denied
  // user isn't re-prompted by the OS dialog on every throttled resume.
  Future<void> refreshOnResume({bool force = false}) async {
    if (_shouldSkipResumeRefresh(force)) return;
    resetBrowsing();

    // Guard: one refresh at a time, skip if location init is in progress.
    if (locationLoading.value || _refreshing) {
      // Only queue a retry when a refreshOnResume() call is actually blocked
      // by the shared _refreshing flag — a locationLoading-only block (cold
      // start / GPS just turned on, routed through _initLocation()) has no
      // in-flight call holding _refreshing to ever drain this later. Whichever
      // of refreshOnResume()'s or _refreshLocation()'s own finally block runs
      // next (both share _refreshing, so either could be the one holding it)
      // drains the flag and fires the queued retry — see both finally blocks.
      if (_refreshing) _pendingResumeRefresh = true;
      return;
    }
    _refreshing = true;
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // GPS is off — keep userLocation at last-known, just return.
        return;
      }

      // Silent read only — see refreshOnResume()'s doc comment for why this
      // never calls requestPermission().
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        locationPermissionGranted.value = false;
        return;
      }
      locationPermissionGranted.value = true;

      if (userLocation.value == null) {
        // No fix ever obtained (fresh install) — run full init.
        if (_initRunning) return;
        locationLoading.value = true;
        await _initLocation();
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      userLocation.value = LatLng(pos.latitude, pos.longitude);
      locationRefreshedTrigger.value++;

      final ctx = await _loadContext(pos.latitude, pos.longitude);
      if (ctx == null) return;
      _publishResolvedContext(ctx);
    } catch (_) {
    } finally {
      _refreshing = false;
      if (_pendingResumeRefresh) {
        _pendingResumeRefresh = false;
        unawaited(refreshOnResume(force: true));
      }
    }
  }
}
