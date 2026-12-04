import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import '../../../../models/browse_item.dart';
import '../../../trip/trip_strings_final_aa.dart';
import '../models/taxi_ways_models.dart';
import '../taxi_ways_strings.dart';
import '../trip_strings_a6.dart';
import 'journey_driver_card.dart';
import 'way_driver_row.dart';

class WayPlanStackCard extends StatelessWidget {
  final WayPlan plan;
  final int planIndex;
  final String? bestReason;
  final VoidCallback onOpen;
  final Map<int, WayDriver> chosen;
  final int people;
  final void Function(WayLeg leg)? onChangeDriver;

  const WayPlanStackCard({
    super.key,
    required this.plan,
    required this.planIndex,
    required this.onOpen,
    this.bestReason,
    this.chosen = const {},
    this.people = 1,
    this.onChangeDriver,
  });

  String get _subtitle {
    final total = chosen.isEmpty ? plan.total : plan.totalWith(chosen, people: people);
    if (plan.isDirectCover) return TripStringsFinalAa.coverCarsAbout(plan.carHires, total);
    if (bestReason != null && plan.legs.length > 1) {
      return TaxiWaysStrings.carsChangesAbout(plan.carHires, plan.legs.length - 1, total);
    }
    return TaxiWaysStrings.carsAbout(plan.carHires, total);
  }

  Widget _stop(String name, {required bool first, required bool last}) {
    final change = !first && !last;
    return Row(
      children: [
        Container(
          width: DS.s(16),
          height: DS.s(16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: last ? DesignColors.brandRoyal : DesignColors.surface,
            border: Border.all(color: change ? JourneyInk.changeLine : DesignColors.brandRoyal, width: DS.s(3)),
          ),
        ),
        Gap.h(12),
        Flexible(child: Text(name, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
        if (change) ...[
          Gap.h(8),
          Container(
            padding: DS.sym(h: 8, v: 2),
            decoration: BoxDecoration(color: JourneyInk.warnFill, borderRadius: DS.circular(10)),
            child: Text(TaxiWaysStrings.changeCar, style: Ink3D.text(11, FontWeight.w700, JourneyInk.warnText, letterSpacing: 0)),
          ),
        ],
      ],
    );
  }

  Widget _round(IconData icon, String label, {required bool filled, required VoidCallback onTap}) => Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Tap3D(
          onTap: onTap,
          label: label,
          exclude: true,
          child: Container(
            width: DS.s(44),
            height: DS.s(44),
            decoration: BoxDecoration(color: filled ? DesignColors.brandRoyal : ListingPalette.forest.tint, shape: BoxShape.circle),
            child: Icon(icon, size: DS.s(20), color: filled ? DesignColors.onPrimary : ListingPalette.forest.text),
          ),
        ),
      );

  Widget _leg(WayLeg leg) {
    final pick = chosen[leg.index];
    final d = pick ?? leg.firstDriver;
    final notes = [
      ?TripStringsA6.legSeats(leg),
      if (leg.carsNeeded > 1) TaxiWaysStrings.carsCount(leg.carsNeeded),
    ];
    final more = leg.otherCount;
    final change = onChangeDriver;
    final single = plan.legs.length == 1;
    return Container(
      margin: DS.insets(l: 7),
      padding: DS.insets(l: 18, t: 8, b: 8),
      decoration: BoxDecoration(border: Border(left: BorderSide(color: DesignColors.brandRing, width: DS.s(2)))),
      child: Row(
        children: [
          Art3D(asset: ListingArt.taxi, size: 28, shadowBlur: 2, shadowOffset: const Offset(1, 2)),
          Gap.h(10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (d != null) Text(d.firstName, style: Ink3D.text(13.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                if (more > 0)
                  Tap3D(
                    tapKey: ValueKey('way-more-${plan.planKey}-${leg.index}'),
                    onTap: change == null ? onOpen : () => change(leg),
                    label: TaxiWaysStrings.moreDrivers(more),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: DS.s(40)),
                      child: Align(
                        widthFactor: 1,
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: DS.sym(h: 12, v: 5),
                          decoration: BoxDecoration(
                            color: DesignColors.brandTint,
                            borderRadius: DS.circular(18),
                            border: Border.all(color: DesignColors.brandRoyal),
                          ),
                          child: Text('${TaxiWaysStrings.moreDrivers(more)} ›', style: Ink3D.text(12, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0)),
                        ),
                      ),
                    ),
                  ),
                Text(BrowseItem.inr(leg.fareWith(pick, people)), style: Ink3D.text(12.5, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0)),
                if (notes.isNotEmpty) Text(notes.join(' · '), style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              ],
            ),
          ),
          if (d != null) ...[
            Gap.h(8),
            _round(Icons.call_rounded, single ? TaxiWaysStrings.call : TaxiWaysStrings.callName(d.firstName), filled: true, onTap: () => JourneyDriverCard.call(d)),
            if (d.whatsApp != null) ...[
              Gap.h(8),
              _round(Icons.chat_rounded, single ? TaxiWaysStrings.whatsApp : TaxiWaysStrings.whatsAppName(d.firstName),
                  filled: false, onTap: () => JourneyDriverCard.whatsApp(d)),
            ],
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final best = bestReason != null;
    final open = Tap3D(
      onTap: onOpen,
      label: TaxiWaysStrings.openJourney,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(52)),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: DesignColors.brandButton, borderRadius: DS.circular(26)),
        child: Text(TaxiWaysStrings.openJourney, style: Ink3D.text(14, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0)),
      ),
    );
    final card = PlainCard(
      margin: DS.gapInsets(l: 18, t: best ? 18 : 12, r: 18),
      border: best ? DesignColors.brandRoyal : null,
      onTap: onOpen,
      semanticsLabel: '${TaxiWaysStrings.planName(planIndex)}, $_subtitle',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(TaxiWaysStrings.planName(planIndex), style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          Text(_subtitle, style: Ink3D.text(13, FontWeight.w600, DesignColors.brandNavy, letterSpacing: 0)),
          Gap.v(10),
          for (var i = 0; i < plan.legs.length; i++) ...[
            _stop(plan.legs[i].from.name, first: i == 0, last: false),
            _leg(plan.legs[i]),
          ],
          if (plan.legs.isNotEmpty) _stop(plan.legs.last.to.name, first: false, last: true),
          Gap.v(12),
          open,
        ],
      ),
    );
    if (!best) return card;
    return Stack(
      children: [
        card,
        Positioned(left: DS.s(32), top: DS.s(6), child: const WayBestBadge()),
      ],
    );
  }
}
