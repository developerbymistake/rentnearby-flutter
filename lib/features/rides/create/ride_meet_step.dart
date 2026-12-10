import 'dart:math' show Point;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../config/app_constants.dart';
import '../../../controllers/location_controller.dart';
import '../../../design/design.dart';
import '../../../design/extra/ext_stay_owner.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/input_formatters.dart';
import '../../nearby/widgets/place_search_bar.dart';
import '../../outings/controllers/outing_create_controller.dart';
import '../../outings/outing_look.dart';
import '../../outings/create/create_strings.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_rules.dart';
import '../../map_howto/pin_howto.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../../stay/setup/stay_onboarding_strings.dart';
import '../../stay/setup/stay_onboarding_widgets.dart';
import '../ride_strings.dart';
import 'ride_meet_rules.dart';
import 'ride_meet_search_sheet.dart';

/// Ride step 1 (mock meet_b): full map, Photon search on top (all India), bottom card with the place, the landmark and
/// Continue. Same parts as the stay onboarding pin page (`stay_basic_details_screen.dart` `_pinPage`), no district limit.
class RideMeetStep extends StatefulWidget {
  const RideMeetStep({super.key, required this.c, required this.onBack});

  final OutingCreateController c;
  final VoidCallback onBack;

  static const Key pageKey = ValueKey('ride_meet');
  static const Key searchKey = ValueKey('ride_meet_search');
  static const Key placeKey = ValueKey('ride_meet_place');
  static const Key landmarkKey = ValueKey('ride_meet_landmark');
  static const Key backKey = ValueKey('ride_meet_back');

  static const String pinImage = 'ride_meet_pin';
  static const double placeZoom = 15;
  static const double userZoom = 12;
  static const double indiaZoom = 4.2;

  /// Test seam for the phone point (bias of the search, first camera).
  @visibleForTesting
  static LatLng? Function()? userPointOverride;

  static LatLng? userPoint() {
    final o = userPointOverride;
    if (o != null) return o();
    return Get.isRegistered<LocationController>() ? Get.find<LocationController>().userLocation.value : null;
  }

  @visibleForTesting
  static Future<({String address, String district})> Function(GeoPoint point)? addressOverride;

  /// The same lookup the stay pin page uses.
  static Future<({String address, String district})> addressAt(GeoPoint point) async {
    final o = addressOverride;
    if (o != null) return o(point);
    final ctx = await Get.find<LocationController>().resolveDistrictAt(point.latitude, point.longitude, includeAddress: true);
    return (address: ctx.address ?? ctx.district.name, district: ctx.district.name);
  }

  @override
  State<RideMeetStep> createState() => _RideMeetStepState();
}

class _RideMeetStepState extends State<RideMeetStep> {
  final _landmarkFocus = FocusNode();
  MapLibreMapController? _map;
  bool _styleReady = false;
  Symbol? _pin;
  GeoPoint? _shown;
  LatLng? _aimed;
  Worker? _pointWorker;

  OutingCreateController get c => widget.c;
  ListingTone get _tone => OutingLook.tone(c.kind);

  @override
  void initState() {
    super.initState();
    _pointWorker = ever(c.draft, (_) => _syncPin());
    _landmarkFocus.addListener(() {
      if (!_landmarkFocus.hasFocus) c.commitText();
    });
  }

  @override
  void dispose() {
    _pointWorker?.dispose();
    _landmarkFocus.dispose();
    super.dispose();
  }

  CameraPosition get _firstCamera {
    final p = c.draft.value.meetPoint;
    if (p != null) return CameraPosition(target: LatLng(p.latitude, p.longitude), zoom: RideMeetStep.placeZoom);
    final me = RideMeetStep.userPoint();
    if (me != null) return CameraPosition(target: me, zoom: RideMeetStep.userZoom);
    return const CameraPosition(target: LatLng(AppConstants.fallbackLat, AppConstants.fallbackLng), zoom: RideMeetStep.indiaZoom);
  }

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null || !mounted) return;
    await map.addImage(RideMeetStep.pinImage, await _pinBytes());
    _styleReady = true;
    _shown = null;
    await _syncPin();
    await _flyToAimed();
  }

  Future<void> _syncPin() async {
    final map = _map;
    final p = c.draft.value.meetPoint;
    if (map == null || !_styleReady || !mounted || p == _shown) return;
    _shown = p;
    final pin = _pin;
    if (p == null) {
      if (pin != null) {
        _pin = null;
        await map.removeSymbol(pin);
      }
      return;
    }
    final at = LatLng(p.latitude, p.longitude);
    if (pin != null) {
      await map.updateSymbol(pin, SymbolOptions(geometry: at));
    } else {
      _pin = await map.addSymbol(SymbolOptions(geometry: at, iconImage: RideMeetStep.pinImage, iconSize: 1.5, iconAnchor: 'bottom'));
    }
  }

  static Future<Uint8List> _pinBytes() async {
    const double w = 40, h = 52, cx = w / 2, cy = 18, r = 16;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, w, h));
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(cx, h - 2), width: 14, height: 5),
      Paint()
        ..color = UtilTokens.pinShadow.withValues(alpha: UtilTokens.pinShadowAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    final path = Path()
      ..addOval(Rect.fromCircle(center: const Offset(cx, cy), radius: r))
      ..moveTo(cx - 8, cy + r - 4)
      ..quadraticBezierTo(cx - 5, h - 6, cx, h)
      ..quadraticBezierTo(cx + 5, h - 6, cx + 8, cy + r - 4)
      ..close();
    canvas.drawPath(path, Paint()..color = UtilTokens.pinBody);
    canvas.drawCircle(const Offset(cx, cy), 6.5, Paint()..color = UtilTokens.pinDot);
    final img = await recorder.endRecording().toImage(w.toInt(), h.toInt());
    final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    return bytes.buffer.asUint8List();
  }

  // The same move as the stay pin page (`add_listing_location_mixin.dart` `_flyToAimed`): kept until the map is ready.
  void _fly(GeoPoint p) {
    _aimed = LatLng(p.latitude, p.longitude);
    _flyToAimed();
  }

  Future<void> _flyToAimed() async {
    await WidgetsBinding.instance.endOfFrame;
    final aim = _aimed;
    final map = _map;
    if (aim == null || map == null || !_styleReady || !mounted) return;
    final update = CameraUpdate.newLatLngZoom(aim, RideMeetStep.placeZoom);
    final done = await map.animateCamera(update);
    // false = the animation was cancelled on the way; jump instead.
    if (done == false && mounted && _map == map && _aimed == aim) await map.moveCamera(update);
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    final hit = await RideMeetSearchSheet.show(context, bias: RideMeetStep.userPoint());
    if (hit == null || !mounted) return;
    final point = GeoPoint(latitude: hit.latLng.latitude, longitude: hit.latLng.longitude);
    if (!c.pickMeetPlace(name: hit.name, district: hit.district, state: hit.state, point: point)) {
      AppToast.error(CreateStrings.meetOutsideIndia);
      return;
    }
    _fly(point);
  }

  Future<void> _tapMap(LatLng at) async {
    FocusScope.of(context).unfocus();
    final point = GeoPoint(latitude: at.latitude, longitude: at.longitude);
    if (!c.dropMeetPin(point)) {
      AppToast.error(CreateStrings.meetOutsideIndia);
      return;
    }
    try {
      final found = await RideMeetStep.addressAt(point);
      if (mounted) c.nameMeetPin(point, address: found.address, district: found.district);
    } catch (_) {
      if (mounted && identical(c.draft.value.meetPoint, point)) AppToast.error(CreateStrings.meetNoAddress);
    }
  }

  void _continue() {
    FocusScope.of(context).unfocus();
    c.commitText();
    c.next();
  }

  Widget _mapView() => MapLibreMap(
    styleString: 'assets/map_style.json',
    initialCameraPosition: _firstCamera,
    compassEnabled: false,
    rotateGesturesEnabled: false,
    tiltGesturesEnabled: false,
    myLocationEnabled: false,
    trackCameraPosition: false,
    gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
    attributionButtonMargins: const Point(-200.0, 0.0),
    onMapCreated: (map) {
      _map = map;
      _styleReady = false;
      _pin = null;
      _shown = null;
    },
    onStyleLoadedCallback: _onStyleLoaded,
    onMapClick: (_, at) => _tapMap(at),
  );

  Widget _top(double safeTop) => Positioned(
    left: OnbLook.headerSide,
    top: safeTop + OnbLook.headerGap,
    right: OnbLook.headerSide,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: DS.sym(h: 8, v: 6),
          child: OnbProgressBar(count: c.steps.length, index: c.step.value),
        ),
        Row(
          children: [
            OnbHeaderButton(
              tapKey: RideMeetStep.backKey,
              icon: Icons.chevron_left_rounded,
              label: MaterialLocalizations.of(context).backButtonTooltip,
              onTap: widget.onBack,
            ),
            Gap.h(10),
            Expanded(
              child: Obx(() {
                final d = c.draft.value;
                return KeyedSubtree(
                  key: RideMeetStep.searchKey,
                  child: PlaceSearchBarView(
                    compact: true,
                    label: d.hasMeetPlace ? d.meetPlace : null,
                    hint: CreateStrings.meetSearchHint,
                    clearLabel: StayOnboardingStrings.clearSearch,
                    onTap: _search,
                    onClear: d.hasMeetPlace ? c.clearMeetPlace : null,
                  ),
                );
              }),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _place() => Obx(() {
    final d = c.draft.value;
    final has = d.hasMeetPlace;
    final detail = d.meetDetail;
    return Container(
      key: RideMeetStep.placeKey,
      padding: DS.sym(h: 16, v: 13),
      decoration: BoxDecoration(color: OnbLook.tint, borderRadius: DS.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            has ? d.meetName : CreateStrings.meetPickFirst,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: has ? OnbLook.valueStyle : OnbLook.hintStyle,
          ),
          if (has && detail != null) Text(detail, style: Ink3D.text(12.5, FontWeight.w400, OnbLook.copy, letterSpacing: 0)),
        ],
      ),
    );
  });

  Widget _landmark() => ValueListenableBuilder<TextEditingValue>(
    valueListenable: c.landmarkText,
    builder: (_, v, _) => Obx(() {
      final phone = RideMeetRules.landmarkHasPhone(v.text);
      final server = c.fieldError.value == OutingStepId.meet ? c.fieldErrorLine : null;
      return StayObField(
        key: RideMeetStep.landmarkKey,
        controller: c.landmarkText,
        focusNode: _landmarkFocus,
        look: OnbBoxLook.outline,
        inputFormatters: [...noEmojiInputFormatters, LengthLimitingTextInputFormatter(OutingRules.meetLandmarkMax)],
        hint: CreateStrings.landmarkHint,
        errorText: phone ? OwnerSharedStrings.noPhone : server,
      );
    }),
  );

  Widget _card(bool typing) => DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(OnbLook.sheetRadius))),
      boxShadow: OnbLook.sheetShadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: DS.gapInsets(l: OnbLook.side, t: typing ? 14 : 20, r: OnbLook.side),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // While typing the search bar above still names the place.
                if (!typing) ...[
                  Semantics(header: true, child: Text(RideStrings.meetTitle, style: OnbLook.titleStyle(21))),
                  Gap.v(6),
                  HintLine3D(tone: _tone, text: RideStrings.meetSub),
                  _place(),
                ],
                OnbLabel(RideStrings.landmark, required: true, top: !typing),
                _landmark(),
              ],
            ),
          ),
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: c.landmarkText,
          builder: (_, v, _) => Obx(() {
            final ok = c.meetReady(v.text);
            return OnbBottom(label: RideStrings.next, enabled: ok, onTap: ok ? _continue : null);
          }),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final typing = FlowKeyboard.isOpen(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        key: RideMeetStep.pageKey,
        resizeToAvoidBottomInset: false,
        backgroundColor: DesignColors.scaffold,
        body: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Stack(
            children: [
              Positioned.fill(
                child: KeyboardShield(
                  child: ColoredBox(color: StayOwnerInk.mapBase, child: _mapView()),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                right: 0,
                height: safeTop + DS.s(150),
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          OnbLook.deep.withValues(alpha: Alpha.high),
                          OnbLook.deep.withValues(alpha: Alpha.none),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              _top(safeTop),
              Positioned(
                left: 0,
                right: 0,
                // While typing the card may grow over the top bar, which stays visible whenever the card leaves room.
                top: safeTop + DS.s(typing ? 8 : 120),
                bottom: 0,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: KeyboardDock(
                    safeArea: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: DS.insets(l: 12, r: 16, b: 12),
                          child: Text(StayOnboardingStrings.osm, style: Ink3D.text(9.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                        ),
                        Flexible(child: _card(typing)),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(child: PinHowToHost(line: CreateStrings.howtoRide, tone: _tone)),
            ],
          ),
        ),
      ),
    );
  }
}
