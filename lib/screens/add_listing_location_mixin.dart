import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import '../design/design.dart';
import '../design/extra/ext_stay_owner.dart';
import '../config/app_constants.dart';
import '../controllers/location_controller.dart';
import '../models/city_model.dart';
import '../models/location_context.dart';
import '../repositories/district_boundary_repository.dart';
import '../utils/app_toast.dart';
import '../utils/geo_point_in_polygon.dart';
import '../utils/input_formatters.dart';

/// Per-flow styling for the shared location/address subsystem, shared by
/// Stay and Taxi setup — everything that differs between their otherwise
/// identical map/pin/district/address mechanism, taken as one bundle instead
/// of scattering individual color/text parameters across every call site.
class LocationStepStyle {
  final String circleColorHex;
  final String userDotColorHex;
  final Color accentColor;
  final Color addressSpinnerColor;
  final IconData addressPrefixIcon;
  final String pinStepTitle;
  final String pinHintNoun;
  final ListingTone? tone;

  const LocationStepStyle({
    required this.circleColorHex,
    required this.userDotColorHex,
    required this.accentColor,
    required this.addressSpinnerColor,
    required this.addressPrefixIcon,
    required this.pinStepTitle,
    required this.pinHintNoun,
    this.tone,
  });
}

class AutoFilledText {
  AutoFilledText(this.controller);

  final TextEditingController controller;
  String? _auto;

  void fill(String value) {
    if (value.isEmpty) return;
    if (controller.text.trim().isNotEmpty && controller.text != _auto) return;
    _auto = value;
    controller.text = value;
  }
}

/// Shared map/GPS/district/address subsystem, shared by Stay and Taxi setup's
/// Location + Address steps — identical mechanism in both flows (pin
/// placement, the live-position safety check, resume-only pin
/// unstick, district/address reverse-geocode). Type, price, photos, step
/// navigation, and the save payload assembly stay in each host screen —
/// this mixin owns only what's inside
/// the map/location/address steps themselves.
mixin AddListingLocationMixin<T extends StatefulWidget> on State<T> {
  MapLibreMapController? _mapController;
  Symbol? _nativePin;
  double _currentZoom = 14.0;
  final double _minZoom = 10.0;
  final _addressCtrl = TextEditingController();
  final _addressFocusNode = FocusNode();
  late final _addressAuto = AutoFilledText(_addressCtrl);

  DistrictModel? _resolvedDistrict;
  CityModel? _resolvedCity;
  bool _isResolvingDistrict = false;
  bool _showAddressResolveOverlay = false;
  bool _pinManuallyPlaced = false;
  int _districtResolveGeneration = 0;
  Worker? _userLocationWorker;
  Worker? _resumeRefreshWorker;
  LatLng? _selectedLocation;
  LatLng? _prefilledPin;
  LatLng? _userLocation;
  Circle? _userDot;
  final _locationCtrl = Get.find<LocationController>();
  bool _mapReady = false;
  bool _cameraInitialized = false;
  // A place the user chose: kept until the map is ready, and the district fit must not pull away from it.
  ({LatLng target, double zoom})? _aimed;
  late LocationStepStyle _style;
  VoidCallback? _onOnboardingClosed;
  bool _lastResolveOnboardingClosed = false;
  bool Function(DistrictModel district)? _onboardingGrandfathered;

  final _boundaryRepo = DistrictBoundaryRepository();
  Map<String, dynamic>? _districtBoundaryGeoJson;
  String? _boundaryDistrictId;
  bool _boundarySourceAdded = false;
  Worker? _districtWorker;
  LatLngBounds? _districtCameraBounds;
  bool _isFetchingBoundary = false;

  // ── Public surface for the host screen ──────────────────────────────────

  LatLng? get userLocation => _userLocation;
  LatLng? get selectedLocation => _selectedLocation;
  LatLng? get pinnedOrLiveLocation => _selectedLocation ?? _userLocation;
  String? get selectedDistrictId => _resolvedDistrict?.id;
  String? get resolvedCityId => _resolvedCity?.id;
  String? get resolvedDistrictName => _resolvedDistrict?.name;
  String? get resolvedCityName => _resolvedCity?.name;
  bool get isResolvingDistrict => _isResolvingDistrict;
  bool get lastResolveOnboardingClosed => _lastResolveOnboardingClosed;
  bool get showAddressResolveOverlay => _showAddressResolveOverlay;
  String get trimmedAddress => _addressCtrl.text.trim();
  bool get hasAddressText => _addressCtrl.text.trim().isNotEmpty;
  int? get addressMaxLength => null;
  bool get hasLocationOrAddressChanges =>
      _selectedLocation != null || _addressCtrl.text.isNotEmpty;

  void focusAddressField() => _addressFocusNode.requestFocus();
  TextEditingController get addressController => _addressCtrl;
  FocusNode get addressFocusNode => _addressFocusNode;
  bool get isFetchingBoundary => _isFetchingBoundary;
  void recenterOnUser() {
    final me = _userLocation;
    _aimed = null;
    if (me != null) _animateTo(me, pinOpenZoom ?? 15.0);
  }

  // Opt-in hooks (taxi keeps the defaults).
  void onPinChanged({bool manual = true}) {}
  void onPinRefused() {}
  Widget? get mapOverlay => null;
  // Set both only where the map opens on the pin instead of the whole district; read after the first build.
  double? get pinOpenZoom => null;
  double? get pinMinZoom => null;
  bool get keepTypedAddress => false;
  void onAddressResolved(List<String> parts) {}

  double get _openZoom => pinOpenZoom ?? 14.0;
  double get _floorZoom => pinMinZoom ?? _minZoom;

  bool canPinAt(LatLng p) {
    final geojson = _districtBoundaryGeoJson;
    return geojson == null || isPointInGeoJsonFeatureCollection(p.latitude, p.longitude, geojson);
  }

  // The city search lists only the district; until its boundary loads, only the state.
  bool canListPlace(LatLng p, String stateName) {
    if (_districtBoundaryGeoJson != null) return canPinAt(p);
    final state = _locationCtrl.effectiveDistrict?.stateName;
    return state == null || state.toLowerCase() == stateName.toLowerCase();
  }

  bool pinPlace(LatLng target) {
    if (!canPinAt(target)) {
      _warnOutsideDistrict();
      return false;
    }
    _placePin(target);
    moveMapTo(target, zoom: _openZoom);
    return true;
  }

  void _warnOutsideDistrict() {
    final name = _locationCtrl.effectiveDistrict?.name;
    AppToast.warning(name != null ? 'You can only pin within $name district' : 'You can only pin within your current district');
  }

  void _placePin(LatLng latLng) {
    _pinManuallyPlaced = true;
    setState(() => _selectedLocation = latLng);
    _setNativePin(latLng);
    onPinChanged();
  }

  void moveMapTo(LatLng target, {double zoom = 14.0}) {
    _aimed = (target: target, zoom: zoom);
    _flyToAimed();
  }

  Future<void> _flyToAimed() async {
    await WidgetsBinding.instance.endOfFrame;
    final aim = _aimed;
    final ctrl = _mapController;
    if (aim == null || ctrl == null || !_mapReady || !mounted) return;
    final update = CameraUpdate.newLatLngZoom(aim.target, aim.zoom);
    final done = await ctrl.animateCamera(update);
    // false = the animation was cancelled on the way; jump instead.
    if (done == false && mounted && _mapController == ctrl && _aimed == aim) await ctrl.moveCamera(update);
  }

  // Edit flows: call after initLocationTracking to restore a saved pin and address.
  void prefillLocation(LatLng pin, String? address) {
    _pinManuallyPlaced = true;
    _prefilledPin = pin;
    _selectedLocation = pin;
    if (address != null && address.isNotEmpty) _addressCtrl.text = address;
  }

  void snapLocationToUserIfUnset() {
    if (_selectedLocation == null) setState(() => _selectedLocation = _userLocation);
  }

  // Sole resolve trigger left in this subsystem — always fresh, immediately,
  // for wherever the pin currently is.
  void resolveAddressIfNeeded() {
    final loc = _selectedLocation;
    if (loc != null) _resolveDistrictForPin(loc);
  }

  void initLocationTracking({
    required LocationStepStyle style,
    VoidCallback? onLocationStale,
    VoidCallback? onOnboardingClosed,
    bool Function(DistrictModel district)? onboardingGrandfathered,
  }) {
    _style = style;
    _onOnboardingClosed = onOnboardingClosed;
    _onboardingGrandfathered = onboardingGrandfathered;
    _addressCtrl.addListener(_onAddressChanged);
    _userLocation = _locationCtrl.userLocation.value;
    _selectedLocation = _locationCtrl.userLocation.value;
    _userLocationWorker = ever<LatLng?>(_locationCtrl.userLocation, _onUserLocationChanged);
    if (_userLocation != null) _onUserLocationChanged(_userLocation);
    // A resume refresh moves an untouched pin to GPS and says so; a placed pin stays, silently.
    _resumeRefreshWorker = ever<int>(_locationCtrl.resumeLocationRefreshedTrigger, (_) {
      if (!mounted) return;
      final newLoc = _locationCtrl.userLocation.value;
      _onUserLocationChanged(newLoc);
      if (_pinManuallyPlaced) return;
      if (newLoc != null) _resolveDistrictForPin(newLoc);
      onLocationStale?.call();
    });
    // Covers district resolution completing (or changing) after the Location
    // step is already open — the initial fetch itself is triggered from
    // _onStyleLoaded, once the map exists to render into.
    _districtWorker = ever<DistrictModel?>(_locationCtrl.selectedDistrict, (_) {
      _fetchAndRenderBoundaryForCurrentDistrict();
    });
  }

  void disposeLocationTracking() {
    _userLocationWorker?.dispose();
    _resumeRefreshWorker?.dispose();
    _districtWorker?.dispose();
    _addressCtrl.removeListener(_onAddressChanged);
    _addressCtrl.dispose();
    _addressFocusNode.dispose();
  }

  // Host calls this with false on every Location-step exit (map widget gets
  // disposed by AnimatedSwitcher but these fields would otherwise stay stale).
  // No active: true call site exists — re-entering step 1 always rebuilds a
  // fresh MapLibreMap, which repopulates every field below via its own
  // onMapCreated/onStyleLoadedCallback regardless.
  void setLocationStepActive(bool active) {
    if (active) return;
    _mapController = null;
    _mapReady = false;
    _cameraInitialized = false;
    _aimed = null;
    _nativePin = null;
    _boundarySourceAdded = false;
    _userDot = null;
  }

  // ── Internal mechanism (verbatim from the pre-extraction Add screens) ───

  // Keeps _userLocation tied to the CURRENT GPS fix always (read live by the
  // pin-distance check) — but the visual pin/camera only follow it until
  // the user manually places a pin. After that, the pin stays exactly where
  // placed (surviving step navigation and app resume) — only a fresh manual
  // tap moves it again; GPS updates keep _userLocation accurate in the
  // background so a later tap validates against where the user really is.
  // Purely local coordinate tracking — no network calls here; district/city/
  // address are resolved once, at the Next-click transition into the Address
  // step (see resolveAddressIfNeeded).
  void _onUserLocationChanged(LatLng? newLoc) {
    if (!mounted || newLoc == null) return;
    final firstFix = _userLocation == null;
    _userLocation = newLoc;
    if (_pinManuallyPlaced) {
      // The map is built only once a fix exists, also when a place was picked before it.
      if (firstFix) setState(() {});
      return;
    }
    setState(() => _selectedLocation = newLoc);
    _setNativePin(newLoc);
    _updateNativeUserDot(newLoc);
    if (_aimed == null) _animateTo(newLoc, _currentZoom);
    onPinChanged(manual: false);
  }

  void _onAddressChanged() {
    if (mounted) setState(() {});
  }

  void _animateTo(LatLng target, double zoom) {
    if (!_mapReady || _mapController == null || !mounted) return;
    _mapController!.animateCamera(CameraUpdate.newLatLngZoom(target, zoom));
  }

  Future<void> _onStyleLoaded() async {
    _mapReady = true;
    if (!mounted) return;
    final ctrl = _mapController;
    if (ctrl == null) return;
    final pinBytes = await _buildPinImage();
    await ctrl.addImage('location_pin', pinBytes);
    _fetchAndRenderBoundaryForCurrentDistrict();
    _initNativeUserDot();
    if (_selectedLocation != null) await _setNativePin(_selectedLocation!);
    if (_userLocation != null && !_cameraInitialized) {
      _cameraInitialized = true;
      if (_aimed == null) _animateTo(pinOpenZoom == null ? _userLocation! : pinnedOrLiveLocation!, _openZoom);
    }
    if (_aimed != null) _flyToAimed();
  }

  static Future<Uint8List> _buildPinImage() async {
    const double w = 40, h = 52, cx = w / 2, cy = 18, r = 16;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w, h));

    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h - 2), width: 14, height: 5),
      Paint()
        ..color = UtilTokens.pinShadow.withValues(alpha: UtilTokens.pinShadowAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    final body = Paint()..color = UtilTokens.pinBody;
    final path = Path()
      ..addOval(Rect.fromCircle(center: const Offset(cx, cy), radius: r))
      ..moveTo(cx - 8, cy + r - 4)
      ..quadraticBezierTo(cx - 5, h - 6, cx, h)
      ..quadraticBezierTo(cx + 5, h - 6, cx + 8, cy + r - 4)
      ..close();
    canvas.drawPath(path, body);

    canvas.drawCircle(const Offset(cx, cy), 6.5, Paint()..color = UtilTokens.pinDot);

    final img = await recorder.endRecording().toImage(w.toInt(), h.toInt());
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    return bytes.buffer.asUint8List();
  }

  // Fetches (once per district, in-memory cached in the repo itself) and
  // renders the real polygon for whichever district the user is currently
  // in. Called from _onStyleLoaded and again whenever selectedDistrict
  // resolves/changes while the step is already open.
  Future<void> _fetchAndRenderBoundaryForCurrentDistrict() async {
    final district = _locationCtrl.effectiveDistrict;
    if (district == null) return;
    final myDistrictId = district.id;
    // Same district already fetched (e.g. re-entering this step on a fresh
    // MapLibreMap instance after AnimatedSwitcher rebuilt it) — re-render
    // onto the new map without hitting the network again.
    final cachedGeoJson = _districtBoundaryGeoJson;
    if (myDistrictId == _boundaryDistrictId && cachedGeoJson != null) {
      await _renderDistrictBoundary(cachedGeoJson);
      return;
    }
    setState(() => _isFetchingBoundary = true);
    final geojson = await _boundaryRepo.getBoundary(myDistrictId);
    if (!mounted || _locationCtrl.effectiveDistrict?.id != myDistrictId) return;
    setState(() => _isFetchingBoundary = false);
    if (geojson == null) {
      AppToast.info(
          "Couldn't load your district's boundary — you can still pin; we'll double-check before you continue.",
          compact: true);
      return;
    }
    _boundaryDistrictId = myDistrictId;
    _districtBoundaryGeoJson = geojson;
    _dropPinOutsideDistrict();
    await _renderDistrictBoundary(geojson);
  }

  // A pin placed before the boundary was known could not be checked then.
  void _dropPinOutsideDistrict() {
    final pin = _selectedLocation;
    if (pin == null || !_pinManuallyPlaced || _isPrefilledPin(pin) || canPinAt(pin)) return;
    _warnOutsideDistrict();
    final back = _prefilledPin ?? _userLocation;
    _pinManuallyPlaced = _prefilledPin != null;
    setState(() => _selectedLocation = back);
    onPinRefused();
    if (back == null) return;
    _setNativePin(back);
    onPinChanged();
    moveMapTo(back, zoom: _openZoom);
  }

  Future<void> _renderDistrictBoundary(Map<String, dynamic> geojson) async {
    final ctrl = _mapController;
    if (ctrl == null || !mounted) return;
    if (!_boundarySourceAdded) {
      await ctrl.addGeoJsonSource('district-boundary-source', geojson);
      // enableInteraction: false on all three — otherwise MapLibre routes a tap
      // that lands on this overlay to a feature-tap instead of onMapClick, so
      // taps "inside" the shaded district would never reach the pin-placement
      // handler at all.
      await ctrl.addFillLayer('district-boundary-source', 'district-boundary-fill',
          FillLayerProperties(fillColor: _style.circleColorHex, fillOpacity: 0.06),
          enableInteraction: false);
      await ctrl.addLineLayer('district-boundary-source', 'district-boundary-glow',
          LineLayerProperties(lineColor: _style.circleColorHex, lineWidth: 6.0,
              lineOpacity: 0.15, lineBlur: 3.0),
          enableInteraction: false);
      await ctrl.addLineLayer('district-boundary-source', 'district-boundary-border',
          LineLayerProperties(lineColor: _style.circleColorHex, lineWidth: 1.8,
              lineOpacity: 0.65, lineDasharray: const [3, 2]),
          enableInteraction: false);
      _boundarySourceAdded = true;
    } else {
      await ctrl.setGeoJsonSource('district-boundary-source', geojson);
    }

    // Pad the district's bbox by 20% on every side — enough room to see just
    // past the border for context, not so much that panning still reaches a
    // neighbouring district. The initial fit-to-bounds below can compute a
    // zoom below _minZoom for a large district; onCameraIdle's floor clamp
    // (see the MapLibreMap widget) catches that and snaps back up to 10, so
    // the district is framed nicely but never zoomed out further than that.
    final bounds = geoJsonFeatureCollectionBounds(geojson);
    if (bounds != null && mounted) {
      final south = bounds[0], west = bounds[1], north = bounds[2], east = bounds[3];
      final latPad = (north - south) * 0.2, lngPad = (east - west) * 0.2;
      setState(() {
        _districtCameraBounds = LatLngBounds(
          southwest: LatLng(south - latPad, west - lngPad),
          northeast: LatLng(north + latPad, east + lngPad),
        );
      });
      // New camera bounds end a running flight natively, so fly to the picked place again.
      if (_aimed != null) {
        _flyToAimed();
        return;
      }
      if (pinOpenZoom != null) return;
      await ctrl.animateCamera(CameraUpdate.newLatLngBounds(
        LatLngBounds(southwest: LatLng(south, west), northeast: LatLng(north, east)),
        left: DS.s(24), top: DS.s(24), right: DS.s(24), bottom: DS.s(24),
      ));
    }
  }

  Future<void> _initNativeUserDot() async {
    final ctrl = _mapController;
    final loc = _userLocation;
    if (ctrl == null || loc == null || !mounted) return;
    _userDot = await ctrl.addCircle(CircleOptions(
      geometry: loc,
      circleRadius: 8.0,
      circleColor: _style.userDotColorHex,
      circleOpacity: 1.0,
      circleStrokeColor: DesignHex.of(FitnessAppTheme.white),
      circleStrokeWidth: 2.5,
    ));
  }

  void _updateNativeUserDot(LatLng loc) {
    final ctrl = _mapController;
    final dot = _userDot;
    if (ctrl == null || dot == null) return;
    ctrl.updateCircle(dot, CircleOptions(geometry: loc));
  }

  // Before the style loads the annotation manager does not exist; _onStyleLoaded places the pin then.
  Future<void> _setNativePin(LatLng latLng) async {
    final ctrl = _mapController;
    if (ctrl == null || !mounted || !_mapReady) return;
    if (_nativePin != null) {
      await ctrl.updateSymbol(_nativePin!, SymbolOptions(geometry: latLng));
    } else {
      _nativePin = await ctrl.addSymbol(SymbolOptions(
        geometry: latLng,
        iconImage: 'location_pin',
        iconSize: 1.5,
        iconAnchor: 'bottom',
      ));
    }
  }

  bool _isPrefilledPin(LatLng pos) {
    final p = _prefilledPin;
    return p != null && (pos.latitude - p.latitude).abs() <= 1e-6 && (pos.longitude - p.longitude).abs() <= 1e-6;
  }

  // District/city/address resolve for the current pin; a newer call supersedes one still in flight.
  Future<void> _resolveDistrictForPin(LatLng pos) async {
    if (!mounted) return;
    final myGeneration = ++_districtResolveGeneration;
    setState(() {
      _lastResolveOnboardingClosed = false;
      _isResolvingDistrict = true;
      _showAddressResolveOverlay = true;
      _resolvedDistrict = null;
      _resolvedCity = null;
    });
    try {
      final ctx = await _locationCtrl.resolveDistrictAt(pos.latitude, pos.longitude, includeAddress: true);
      if (!mounted || myGeneration != _districtResolveGeneration) return;
      // Double-check against the district the client-side boundary check already
      // validated this pin against — catches the rare case where the simplified
      // polygon accepted a tap that the real, full-fidelity boundary resolves to
      // a different district.
      final expectedDistrictId = _boundaryDistrictId;
      if (expectedDistrictId != null && ctx.district.id != expectedDistrictId) {
        setState(() { _isResolvingDistrict = false; _showAddressResolveOverlay = false; });
        AppToast.error(
            'This spot is actually in ${ctx.district.name} district. Please re-pin inside ${_locationCtrl.effectiveDistrict?.name ?? "your district"}.');
        return;
      }
      if (_onOnboardingClosed != null &&
          ctx.district.businessOnboardingEnabled == false &&
          !(_isPrefilledPin(pos) && (_onboardingGrandfathered?.call(ctx.district) ?? false))) {
        setState(() { _isResolvingDistrict = false; _showAddressResolveOverlay = false; _lastResolveOnboardingClosed = true; });
        _onOnboardingClosed!();
        return;
      }
      setState(() {
        _resolvedDistrict = ctx.district;
        _resolvedCity = ctx.nearestCity;
        _isResolvingDistrict = false;
        _showAddressResolveOverlay = false;
      });
      final displayName = ctx.address;
      final keepSavedAddress = pos.latitude == _prefilledPin?.latitude &&
          pos.longitude == _prefilledPin?.longitude &&
          _addressCtrl.text.trim().isNotEmpty;
      if (displayName != null && displayName.isNotEmpty) {
        final parts = displayName.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
        final line = parts.take(3).join(', ');
        if (keepTypedAddress) {
          _addressAuto.fill(line);
        } else if (!keepSavedAddress) {
          _addressCtrl.text = line;
        }
        onAddressResolved(parts);
      }
      if (ctx.nearestCity != null) {
        _locationCtrl.loadCitiesForDistrict(ctx.district.id, forceRefresh: true);
      }
    } on DistrictNotFoundException {
      if (!mounted || myGeneration != _districtResolveGeneration) return;
      setState(() { _isResolvingDistrict = false; _showAddressResolveOverlay = false; });
      AppToast.error("This area isn't in a serviceable location yet.");
    } catch (_) {
      if (!mounted || myGeneration != _districtResolveGeneration) return;
      setState(() { _isResolvingDistrict = false; _showAddressResolveOverlay = false; });
      AppToast.error('Could not verify the district for this location. Please try again.');
    }
  }

  // ── Step widgets ─────────────────────────────────────────────────────────

  ListingTone get _tone => _style.tone ?? ListingTone.indigo;

  bool get _taxiCard => _style.tone == null && _style.pinHintNoun == 'taxi';

  String get _pinTitle {
    final t = _style.pinStepTitle.trim();
    return t.endsWith('*') ? t.substring(0, t.length - 1).trim() : t;
  }

  Widget _card({required String art, required String title, required Widget child}) => FormSectionCard(
        tone: _tone,
        art: art,
        title: title,
        tag: _taxiCard ? null : 'Required',
        requiredMark: _taxiCard,
        artSide: _taxiCard ? FormArtSide.right : FormArtSide.left,
        child: child,
      );

  Widget locationStepWidget() {
    final pinned = _selectedLocation;
    return KeyedSubtree(
      key: const ValueKey(1),
      child: _card(
        art: ListingArt.roundPushpin,
        title: _pinTitle,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          HintLine3D(
            tone: _tone,
            busy: _isFetchingBoundary,
            text: _userLocation != null
                ? (pinned != null
                    ? 'Pinned — tap inside your district to adjust'
                    : 'Tap inside your district to pin your ${_style.pinHintNoun}')
                : 'Waiting for your GPS location...',
          ),
          if (_userLocation == null)
            MapWait3D(tone: _tone, text: 'Getting your location...')
          else
            MapFrame3D(
              onMyLocation: recenterOnUser,
              child: _withOverlay(pinMap()),
            ),
          Visibility(
            visible: pinned != null,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: CoordsLine3D(
              tone: _tone,
              text: pinned == null ? '' : '${pinned.latitude.toStringAsFixed(5)}, ${pinned.longitude.toStringAsFixed(5)}',
              credit: '© OpenStreetMap contributors',
            ),
          ),
        ]),
      ),
    );
  }

  // The bare pin map (tap to pin inside the district); hosts place it full screen or inside MapFrame3D.
  Widget pinMap() => MapLibreMap(
      styleString: 'assets/map_style.json',
      initialCameraPosition: CameraPosition(
        target: (pinOpenZoom == null ? _userLocation : pinnedOrLiveLocation) ??
            const LatLng(AppConstants.fallbackLat, AppConstants.fallbackLng),
        zoom: _openZoom,
      ),
      minMaxZoomPreference: MinMaxZoomPreference(pinMinZoom, null),
      compassEnabled: false,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      myLocationEnabled: false,
      trackCameraPosition: true,
      gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
      attributionButtonMargins: const Point(-200.0, 0.0),
      // Panning/zooming is capped to the current district's own padded bounds once its boundary loads.
      cameraTargetBounds: _districtCameraBounds != null
          ? CameraTargetBounds(_districtCameraBounds!)
          : CameraTargetBounds.unbounded,
      onMapCreated: (ctrl) {
        _mapController = ctrl;
        _currentZoom = _openZoom;
        _nativePin = null;
        _boundarySourceAdded = false;
        _userDot = null;
      },
      onStyleLoadedCallback: _onStyleLoaded,
      onCameraMove: (pos) { _currentZoom = pos.zoom; },
      onCameraIdle: () {
        if (_currentZoom < _floorZoom && _mapController != null && mounted) {
          _mapController!.animateCamera(CameraUpdate.zoomTo(_floorZoom));
        }
      },
      onMapClick: (_, latLng) {
        final geojson = _districtBoundaryGeoJson;
        if (geojson != null && !isPointInGeoJsonFeatureCollection(latLng.latitude, latLng.longitude, geojson)) {
          _warnOutsideDistrict();
          return;
        }
        _placePin(latLng);
      },
    );

  Widget _withOverlay(Widget map) {
    final overlay = mapOverlay;
    if (overlay == null) return map;
    return Stack(children: [Positioned.fill(child: map), Positioned(left: DS.s(10), top: DS.s(10), right: DS.s(10), child: overlay)]);
  }

  Widget _placeField(String label, String art, String? value, {bool first = true}) {
    final detecting = value == null && _isResolvingDistrict;
    return PillPickerField(
      tone: _tone,
      label: label,
      firstLabel: first,
      leadingArt: art,
      value: value ?? (detecting ? 'Detecting…' : '—'),
      trailing: value != null ? GpsDot3D(tone: _tone) : const SizedBox.shrink(),
      onTap: null,
    );
  }

  Widget addressStepWidget() => SingleChildScrollView(
    key: const ValueKey(2),
    padding: EdgeInsets.only(bottom: DS.s(24)),
    child: addressFieldsWidget(),
  );

  Widget addressFieldsWidget() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _card(
        art: ListingArt.worldMap,
        title: 'District & City',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _placeField('District', ListingArt.roundPushpin, _resolvedDistrict?.name),
          _placeField('City / Area (optional)', ListingArt.worldMap, _resolvedCity?.name, first: false),
        ]),
      ),
      _card(
        art: _taxiCard ? ListingArt.taxi : ListingArt.stay,
        title: 'Address',
        child: PillField(
          tone: _tone,
          controller: _addressCtrl,
          focusNode: _addressFocusNode,
          maxLength: addressMaxLength,
          inputFormatters: noEmojiInputFormatters,
          hint: 'Street, landmark, nearby place...',
          leadingArt: _taxiCard ? ListingArt.taxi : ListingArt.stay,
          suffix: _isResolvingDistrict
              ? SizedBox(width: DS.s(16), height: DS.s(16), child: CircularProgressIndicator(strokeWidth: 2, color: _tone.g2))
              : null,
        ),
      ),
    ]);
}
