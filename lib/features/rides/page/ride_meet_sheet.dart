import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_look.dart';
import '../../outings/page/outing_page_strings.dart';
import '../../outings/page/sections/outing_facts_card.dart';
import '../../outings/page/sections/outing_section_card.dart';
import '../../outings/outing_strings.dart';
import '../ride_strings.dart';
import 'ride_page_strings.dart';

/// Tap on "Meet at ...": where all riders meet, the landmark, and the point in the phone's map app.
class RideMeetSheet extends StatelessWidget {
  const RideMeetSheet({super.key, required this.meet, this.openMap = OutingMapLink.open, this.event = false});

  /// An event's pin: "Location" in the event tone.
  final bool event;

  final OutingMeet meet;
  final Future<void> Function(GeoPoint point) openMap;

  static const Key sheetKey = ValueKey('ride_meet_sheet');
  static const Key landmarkKey = ValueKey('ride_meet_landmark');
  static const Key mapKey = ValueKey('ride_meet_open_map');

  static Future<void> show(BuildContext context, OutingMeet meet, {Future<void> Function(GeoPoint point)? openMap, bool event = false}) =>
      Sheet3D.show<void>(context, builder: (_) => RideMeetSheet(meet: meet, openMap: openMap ?? OutingMapLink.open, event: event));

  @override
  Widget build(BuildContext context) {
    final tone = event ? OutingLook.event : OutingLook.ride;
    final detail = meet.detail?.trim() ?? '';
    final style = OutingFactRow.valueStyle;
    final sub = Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0);
    return Sheet3D(
      key: sheetKey,
      tone: tone,
      title: event ? OutingStrings.location : RideStrings.meetTitle,
      size: SheetSize.hug,
      footer: GradientPillButton(
        key: mapKey,
        tone: tone,
        label: OutingPageStrings.openMap,
        icon: Icons.map_rounded,
        height: 56,
        onTap: () => openMap(meet.point),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          OutingFactRow(
            icon: Icons.place_rounded,
            fill: OutingLook.factPlace,
            semanticsLabel: detail.isEmpty ? meet.name : '${meet.name}, $detail',
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(meet.name, style: style),
                  if (detail.isNotEmpty) Text(detail, style: sub),
                ],
              ),
            ],
          ),
          OutingFactRow(
            key: landmarkKey,
            icon: Icons.flag_rounded,
            fill: OutingLook.factDate,
            semanticsLabel: '${RidePageStrings.landmark}: ${meet.landmark}',
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(RidePageStrings.landmark, style: sub),
                  Text(meet.landmark, style: style),
                ],
              ),
            ],
          ),
          Gap.v(8),
        ],
      ),
    );
  }
}
