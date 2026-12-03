import 'dart:math' show Point;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../../../config/app_map_state.dart';
import '../../../../design/design.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../outing_page_strings.dart';
import 'outing_facts_card.dart';

/// "Location" title + the 120 map card (mock `.mapc`): the map is built only when the card first shows, never while a
/// full-screen map is open (`mapShouldPause`), and takes no gestures; a tap opens the phone's map app.
class LocationMapCard extends StatefulWidget {
  const LocationMapCard({super.key, required this.point, required this.tone, this.mapBuilder});

  final GeoPoint point;
  final ListingTone tone;

  /// Tests pass a plain box instead of the platform map.
  final WidgetBuilder? mapBuilder;

  static const Key cardKey = ValueKey('outing_location_card');

  @override
  State<LocationMapCard> createState() => _LocationMapCardState();
}

class _LocationMapCardState extends State<LocationMapCard> {
  bool _seen = false;

  Widget _map() => IgnorePointer(
        child: MapLibreMap(
          styleString: 'assets/map_style.json',
          initialCameraPosition: CameraPosition(target: LatLng(widget.point.latitude, widget.point.longitude), zoom: 13),
          compassEnabled: false,
          rotateGesturesEnabled: false,
          tiltGesturesEnabled: false,
          scrollGesturesEnabled: false,
          zoomGesturesEnabled: false,
          myLocationEnabled: false,
          trackCameraPosition: false,
          attributionButtonMargins: const Point(-200.0, 0.0),
        ),
      );

  Widget _pin() {
    final t = widget.tone;
    return IgnorePointer(
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: DS.s(80),
              height: DS.s(80),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.g2.withValues(alpha: Alpha.v10),
                border: Border.all(color: t.g2.withValues(alpha: Alpha.scrim), width: DS.s(2)),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: DS.s(26)),
              child: Icon(Icons.location_on_rounded, size: DS.s(34), color: t.g2),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(color: Color.lerp(Colors.white, Ink3D.hint, 0.18)!);
    // The plan page itself is a pause route: pause only while another screen covers this one.
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    final map = Obx(() {
      final paused = mapShouldPause.value && !onTop;
      if (!_seen || paused) return placeholder;
      return widget.mapBuilder?.call(context) ?? RepaintBoundary(child: _map());
    });
    return Column(
      key: LocationMapCard.cardKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: DS.gapInsets(l: 6, t: 2, r: 6, b: 10),
          child: Semantics(header: true, child: Text(OutingStrings.location, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
        ),
        Semantics(
          button: true,
          label: '${OutingStrings.location}. ${OutingPageStrings.openMap}',
          excludeSemantics: true,
          child: Tap3D(
            onTap: () => OutingMapLink.open(widget.point),
            child: FirstVisible(
              onVisible: () {
                if (mounted && !_seen) setState(() => _seen = true);
              },
              child: Container(
                height: DS.s(OutingLook.mapCard),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(borderRadius: DS.circular(OutingLook.sectionRadius), boxShadow: OutingLook.sectionShadow),
                child: Stack(fit: StackFit.expand, children: [map, _pin()]),
              ),
            ),
          ),
        ),
        Gap.v(14),
      ],
    );
  }
}
