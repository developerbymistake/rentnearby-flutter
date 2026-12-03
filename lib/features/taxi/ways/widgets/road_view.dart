import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import '../../../../models/browse_item.dart';
import '../models/taxi_ways_models.dart';
import '../taxi_ways_strings.dart';
import 'journey_rail.dart';

class RoadView extends StatelessWidget {
  final WayPlan plan;
  final Map<int, WayDriver> chosen;
  final int? selectedLeg;
  final int people;
  final ValueChanged<int> onSelectLeg;

  const RoadView({
    super.key,
    required this.plan,
    required this.chosen,
    required this.onSelectLeg,
    this.people = 1,
    this.selectedLeg,
  });

  Color _line(int legIndex) => JourneyRail.toneFor(legIndex).g1;

  bool _faded(int legIndex) => selectedLeg != null && selectedLeg != legIndex;

  @override
  Widget build(BuildContext context) {
    final legs = plan.legs;
    if (legs.isEmpty) return const SizedBox.shrink();
    final rows = <Widget>[
      JourneyRoadRow(
        mark: RoadMark.start,
        below: _line(legs.first.index),
        child: JourneyRoadPlace(title: legs.first.from.name, caption: TaxiWaysStrings.youStart),
      ),
    ];
    for (var i = 0; i < legs.length; i++) {
      final leg = legs[i];
      final c = _line(leg.index);
      rows.add(JourneyRoadRow(
        above: c,
        below: c,
        faded: _faded(leg.index),
        child: _stretch(leg),
      ));
      if (i < legs.length - 1) {
        final next = legs[i + 1];
        rows.add(JourneyRoadRow(
          mark: RoadMark.change,
          above: c,
          below: _line(next.index),
          child: JourneyRoadPlace(
            title: leg.to.name,
            tag: TaxiWaysStrings.changeCar,
            note: next.meetingPlace != null && next.meetingPlace != leg.to.name
                ? '${TaxiWaysStrings.meetNext} · ${next.meetingPlace}'
                : TaxiWaysStrings.meetNext,
          ),
        ));
      }
    }
    rows.add(JourneyRoadRow(
      mark: RoadMark.end,
      above: _line(legs.last.index),
      child: JourneyRoadPlace(title: legs.last.to.name, caption: TaxiWaysStrings.youArrive),
    ));
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(14), DS.gv(18), DS.s(14), 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }

  Widget _stretch(WayLeg leg) {
    final d = chosen[leg.index] ?? leg.firstDriver;
    return JourneyRoadStretch(
      tone: JourneyRail.toneFor(leg.index),
      art: JourneyArt.forVehicle(d?.vehicleTypeName, d?.seats),
      title: TaxiWaysStrings.subtitle(leg.from.name, leg.to.name),
      lines: [
        ?d?.driverName,
        BrowseItem.inr(d?.groupFare(people) ?? leg.listedFare),
      ],
      selected: selectedLeg == leg.index,
      onTap: () => onSelectLeg(leg.index),
    );
  }
}
