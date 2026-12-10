import 'dart:math' show Point;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../design/design.dart';
import '../../design/extra/ext_stay_owner.dart';
import '../../repositories/district_boundary_repository.dart';
import '../../utils/app_toast.dart';
import '../../utils/geo_point_in_polygon.dart';
import '../../utils/input_formatters.dart';
import '../map_howto/pin_howto.dart';
import '../outings/controllers/outing_create_controller.dart';
import '../outings/create/create_strings.dart';
import '../outings/create/outing_draft.dart';
import '../outings/models/outing_models.dart';
import '../outings/outing_look.dart';
import '../outings/outing_rules.dart';
import '../outings/outing_strings.dart';
import '../owner_core/strings/owner_shared_strings.dart';
import '../rides/create/ride_meet_rules.dart';
import '../rides/create/ride_meet_step.dart';
import '../stay/setup/stay_onboarding_strings.dart';
import '../stay/setup/stay_onboarding_widgets.dart';

/// The meeting point page without the search bar, locked to the creator's district.
class EventPinStep extends StatefulWidget {
  const EventPinStep({super.key, required this.c, required this.onBack});

  final OutingCreateController c;
  final VoidCallback onBack;

  static const Key landmarkKey = ValueKey('event_pin_landmark');
  static const String pinImage = 'ride_meet_pin';
  static const double cityZoom = 10;
  static const double floorZoom = 10;

  @visibleForTesting
  static Future<Map<String, dynamic>?> Function(String districtId)? boundaryOverride;

  @override
  State<EventPinStep> createState() => _EventPinStepState();
}

class _EventPinStepState extends State<EventPinStep> {
  final _landmarkFocus = FocusNode();
  MapLibreMapController? _map;
  Map<String, dynamic>? _boundary;
  LatLngBounds? _bounds;
  Symbol? _pin;
  bool _styled = false;
  GeoPoint? _naming;

  OutingCreateController get c => widget.c;
  ListingTone get _tone => OutingLook.event;

  @override
  void initState() {
    super.initState();
    _loadBoundary();
  }

  @override
  void dispose() {
    _landmarkFocus.dispose();
    super.dispose();
  }

  Future<void> _loadBoundary() async {
    final id = c.area.districtId;
    if (id == null) return;
    final load = EventPinStep.boundaryOverride ?? DistrictBoundaryRepository().getBoundary;
    final g = await load(id);
    if (g == null || !mounted) return;
    final b = geoJsonFeatureCollectionBounds(g);
    setState(() {
      _boundary = g;
      if (b != null) {
        final latPad = (b[2] - b[0]) * 0.2, lngPad = (b[3] - b[1]) * 0.2;
        _bounds = LatLngBounds(southwest: LatLng(b[0] - latPad, b[1] - lngPad), northeast: LatLng(b[2] + latPad, b[3] + lngPad));
      }
    });
  }

  LatLng get _cityCentre {
    for (final city in c.area.items) {
      if (city.cityKey == c.city?.key) return LatLng(city.latitude, city.longitude);
    }
    final p = c.devicePoint!;
    return LatLng(p.latitude, p.longitude);
  }

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null || !mounted) return;
    await map.addImage(EventPinStep.pinImage, await _pinBytes());
    final g = _boundary;
    if (g != null) {
      final color = DesignHex.of(ListingTone.indigo.g2);
      await map.addGeoJsonSource('district-boundary-source', g);
      await map.addFillLayer('district-boundary-source', 'district-boundary-fill', FillLayerProperties(fillColor: color, fillOpacity: 0.06), enableInteraction: false);
      await map.addLineLayer('district-boundary-source', 'district-boundary-glow', LineLayerProperties(lineColor: color, lineWidth: 6.0, lineOpacity: 0.15, lineBlur: 3.0),
          enableInteraction: false);
      await map.addLineLayer('district-boundary-source', 'district-boundary-border', LineLayerProperties(lineColor: color, lineWidth: 1.8, lineOpacity: 0.65, lineDasharray: const [3, 2]),
          enableInteraction: false);
    }
    _styled = true;
    await _syncPin();
  }

  Future<void> _syncPin() async {
    final map = _map;
    final p = c.draft.value.meetPoint;
    if (map == null || !_styled || p == null || !mounted) return;
    final at = LatLng(p.latitude, p.longitude);
    if (_pin != null) {
      await map.updateSymbol(_pin!, SymbolOptions(geometry: at));
    } else {
      _pin = await map.addSymbol(SymbolOptions(geometry: at, iconImage: EventPinStep.pinImage, iconSize: 1.5, iconAnchor: 'bottom'));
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

  Future<void> _tapMap(LatLng at) async {
    FocusScope.of(context).unfocus();
    final g = _boundary;
    if (g != null && !isPointInGeoJsonFeatureCollection(at.latitude, at.longitude, g)) {
      AppToast.warning(CreateStrings.pinInside(c.area.district));
      return;
    }
    final point = GeoPoint(latitude: at.latitude, longitude: at.longitude);
    if (!c.dropMeetPin(point)) return;
    setState(() => _naming = point);
    await _syncPin();
    try {
      final found = await RideMeetStep.addressAt(point);
      if (mounted) c.nameMeetPin(point, address: found.address, district: found.district);
    } catch (_) {
      if (mounted && identical(c.draft.value.meetPoint, point)) AppToast.error(CreateStrings.pinVerifyFailed);
    } finally {
      if (mounted && identical(_naming, point)) setState(() => _naming = null);
    }
  }

  /// A pin with a name, or one still being named.
  bool _pinned(OutingDraft d) => d.meetPoint != null && (d.hasMeetPlace || identical(_naming, d.meetPoint));

  Widget _mapView() => MapLibreMap(
        key: ValueKey(_boundary == null),
        styleString: 'assets/map_style.json',
        initialCameraPosition: CameraPosition(target: _cityCentre, zoom: EventPinStep.cityZoom),
        minMaxZoomPreference: const MinMaxZoomPreference(EventPinStep.floorZoom, null),
        cameraTargetBounds: _bounds != null ? CameraTargetBounds(_bounds!) : CameraTargetBounds.unbounded,
        compassEnabled: false,
        rotateGesturesEnabled: false,
        tiltGesturesEnabled: false,
        myLocationEnabled: false,
        trackCameraPosition: false,
        gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
        attributionButtonMargins: const Point(-200.0, 0.0),
        onMapCreated: (map) {
          _map = map;
          _pin = null;
          _styled = false;
        },
        onStyleLoadedCallback: _onStyleLoaded,
        onMapClick: (_, at) => _tapMap(at),
      );

  Widget _top(double safeTop) => Positioned(
        left: OnbLook.headerSide,
        top: safeTop + OnbLook.headerGap,
        right: OnbLook.headerSide,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: DS.sym(h: 8, v: 6), child: OnbProgressBar(count: c.steps.length, index: c.step.value)),
          Row(children: [
            OnbHeaderButton(icon: Icons.chevron_left_rounded, color: _tone.text, label: MaterialLocalizations.of(context).backButtonTooltip, onTap: widget.onBack),
          ]),
        ]),
      );

  Widget _place() => Obx(() {
        final d = c.draft.value;
        if (!_pinned(d)) return const SizedBox.shrink();
        final detail = d.meetDetail;
        return Container(
          padding: DS.sym(h: 16, v: 13),
          decoration: BoxDecoration(color: OnbLook.tint, borderRadius: DS.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(d.hasMeetPlace ? d.meetName : StayOnboardingStrings.detecting, maxLines: 2, overflow: TextOverflow.ellipsis, style: OnbLook.valueStyle),
            if (detail != null) Text(detail, style: Ink3D.text(12.5, FontWeight.w400, OnbLook.copy, letterSpacing: 0)),
          ]),
        );
      });

  Widget _landmark() => ValueListenableBuilder<TextEditingValue>(
        valueListenable: c.landmarkText,
        builder: (_, v, _) => StayObField(
          key: EventPinStep.landmarkKey,
          controller: c.landmarkText,
          focusNode: _landmarkFocus,
          look: OnbBoxLook.outline,
          inputFormatters: [...noEmojiInputFormatters, LengthLimitingTextInputFormatter(OutingRules.meetLandmarkMax)],
          hint: StayOnboardingStrings.landmarkHint,
          errorText: RideMeetRules.landmarkHasPhone(v.text) ? OwnerSharedStrings.noPhone : null,
        ),
      );

  Widget _card(bool typing) => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(OnbLook.sheetRadius))),
          boxShadow: OnbLook.sheetShadow,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: SingleChildScrollView(
              padding: DS.gapInsets(l: OnbLook.side, t: typing ? 14 : 20, r: OnbLook.side),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (!typing) ...[
                  Semantics(header: true, child: Text(OutingStrings.eventWhereTitle, style: OnbLook.titleStyle(21))),
                  Gap.v(6),
                  Obx(() => HintLine3D(
                        tone: _tone,
                        text: _pinned(c.draft.value) ? CreateStrings.eventPinned : CreateStrings.eventPinHint,
                      )),
                  _place(),
                ],
                OnbLabel(StayOnboardingStrings.landmark, required: true, top: !typing),
                _landmark(),
              ]),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: c.landmarkText,
            builder: (_, v, _) => Obx(() => FlowCta(
                  label: OutingStrings.next,
                  tone: _tone,
                  onNext: c.meetReady(v.text)
                      ? () {
                          FocusScope.of(context).unfocus();
                          c.next();
                        }
                      : null,
                )),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.paddingOf(context).top;
    final typing = FlowKeyboard.isOpen(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: DesignColors.scaffold,
        body: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: Stack(children: [
            Positioned.fill(child: KeyboardShield(child: ColoredBox(color: StayOwnerInk.mapBase, child: _mapView()))),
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
                      colors: [OnbLook.deep.withValues(alpha: Alpha.high), OnbLook.deep.withValues(alpha: Alpha.none)],
                    ),
                  ),
                ),
              ),
            ),
            _top(safeTop),
            Positioned(
              left: 0,
              right: 0,
              top: safeTop + DS.s(typing ? 8 : 120),
              bottom: 0,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: KeyboardDock(
                  safeArea: false,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    Padding(padding: DS.insets(l: 12, r: 16, b: 12), child: Text(StayOnboardingStrings.osm, style: Ink3D.text(9.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0))),
                    Flexible(child: _card(typing)),
                  ]),
                ),
              ),
            ),
            Positioned.fill(child: PinHowToHost(line: CreateStrings.howtoEvent, tone: _tone)),
          ]),
        ),
      ),
    );
  }
}
