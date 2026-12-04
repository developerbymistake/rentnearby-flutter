import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import '../../../../models/browse_item.dart';
import '../../../../utils/contact_launcher.dart';
import '../../guest/taxi_card.dart';
import '../../guest/taxi_navigation.dart';
import '../../taxi_option_sets.dart' show TaxiOptionSets;
import '../models/taxi_ways_models.dart';
import '../taxi_ways_strings.dart';
import '../../../trip/trip_strings_algo_aa.dart';

class JourneyDriverCard extends StatelessWidget {
  final WayDriver driver;
  final Color? color;
  final int otherCount;
  final VoidCallback? onChange;
  final String? caption;
  final bool selected;
  final VoidCallback? onTap;
  final String? seatsNote;
  final ListingTone? tone;
  final String? tag;
  final String? route;
  final Color? linkAbove;

  const JourneyDriverCard({
    super.key,
    required this.driver,
    this.color,
    this.otherCount = 0,
    this.onChange,
    this.caption,
    this.selected = false,
    this.onTap,
    this.seatsNote,
    this.tone,
    this.tag,
    this.route,
    this.linkAbove,
  });

  static String vehicleLine(WayDriver d) {
    final vehicle = d.vehicleCategory != null ? TaxiOptionSets.categoryLabel(d.vehicleCategory) : d.vehicleTypeName;
    return [
      vehicle,
      if (d.seats != null) '${TaxiOptionSets.seatsLabel(d.seats!)} seats',
    ].join(' · ');
  }

  static String fareText(WayDriver d) => d.isEstimate ? TripStringsAlgoAa.about(BrowseItem.inr(d.fare)) : BrowseItem.inr(d.fare);

  static void call(WayDriver d) {
    final phone = d.phone ?? d.whatsApp;
    if (phone == null) {
      TaxiNavigation.openDetail(d.taxiId);
      return;
    }
    ContactLauncher.call(phone);
  }

  static void whatsApp(WayDriver d) {
    final phone = d.whatsApp;
    if (phone != null) ContactLauncher.whatsApp(phone);
  }

  @override
  Widget build(BuildContext context) {
    final d = driver;
    final line = Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.4);
    final part = tag;
    final path = route;
    final seats = seatsNote;
    final t = tone ?? ListingTone.indigo;
    return TaxiLegFrame(
      color: color ?? t.g1,
      picked: selected,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TaxiArtTile(url: d.displayPhotoUrl, art: JourneyArt.forVehicle(d.vehicleTypeName, d.seats)),
              Gap.h(12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (part != null) Text(part.toUpperCase(), style: Ink3D.text(11, FontWeight.w700, Ink3D.grey, letterSpacing: 0.4)),
                    Text(d.driverName, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                    Text(caption ?? vehicleLine(d), style: line),
                    if (path != null) Text(path, style: line),
                  ],
                ),
              ),
            ],
          ),
          Container(height: DS.s(1), margin: EdgeInsets.symmetric(vertical: DS.gv(10)), color: Ink3D.line),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: DS.gh(8),
            children: [
              if (d.repliesInApp) const TaxiTag(TaxiWaysStrings.repliesInApp),
              Text(fareText(d), style: Ink3D.text(18, FontWeight.w700, ListingTone.indigo.text, letterSpacing: 0)),
            ],
          ),
          if (seats != null) Text(seats, style: line),
          Gap.v(10),
          Row(
            children: [
              Expanded(child: TaxiActionButton(action: CalmAction(kind: CalmActionKind.call, label: TaxiWaysStrings.call, onTap: () => call(d)))),
              if (onChange != null && otherCount > 0) ...[
                Gap.h(10),
                Expanded(
                  child: TaxiActionButton(
                    action: CalmAction(kind: CalmActionKind.plain, label: TaxiWaysStrings.otherDrivers(otherCount), icon: Icons.swap_horiz_rounded, onTap: onChange),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
