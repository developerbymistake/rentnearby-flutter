import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import '../../guest/taxi_card.dart';
import '../../../../models/browse_item.dart';
import '../../taxi_option_sets.dart';
import '../models/taxi_ways_models.dart';
import '../taxi_ways_strings.dart';
import '../../../trip/trip_strings_algo_aa.dart';
import '../../../trip/trip_strings_shortlist.dart';

class WayDriverRow extends StatelessWidget {
  static const double _buttonText = 14;
  final WayDriver driver;
  final int people;
  final String? bestReason;
  final VoidCallback onTap;
  final VoidCallback? onCall;
  final bool callBusy;
  final VoidCallback? onShortlist;
  final bool shortlisted;
  final bool shortlistBusy;
  final bool noReply;
  final String? startName;
  final ListingTone? tone;
  final VoidCallback? onWhatsApp;

  const WayDriverRow({
    super.key,
    required this.driver,
    required this.onTap,
    this.people = 1,
    this.bestReason,
    this.onCall,
    this.callBusy = false,
    this.onShortlist,
    this.shortlisted = false,
    this.shortlistBusy = false,
    this.noReply = false,
    this.startName,
    this.tone,
    this.onWhatsApp,
  });

  @override
  Widget build(BuildContext context) {
    final d = driver;
    final from = (startName != null && startName!.isNotEmpty) ? startName! : d.fromName;
    final to = d.toName;
    final vehicle = d.vehicleCategory != null ? TaxiOptionSets.categoryLabel(d.vehicleCategory) : d.vehicleTypeName;
    final best = bestReason != null;
    final cars = d.carsFor(people);
    final price = BrowseItem.inr(d.groupFare(people));
    final routeFrom = (d.routeFromName ?? '').isNotEmpty ? d.routeFromName! : d.fromName;
    final routeTo = (d.routeToName ?? '').isNotEmpty ? d.routeToName! : d.toName;
    final base = d.basedHere ? _basedHere : TripStringsShortlist.basedIn((d.cityName ?? '').isNotEmpty ? d.cityName! : routeFrom);
    final info = [
      vehicle,
      if (d.repliesInApp) TaxiWaysStrings.repliesInApp,
      base,
      if (d.meetAtName != null && d.meetAtName!.isNotEmpty) TripStringsShortlist.startsAt(d.meetAtName!),
    ].join(' · ');
    final route = d.isOnTheWay ? TaxiWaysStrings.going(routeFrom, routeTo) : TaxiWaysStrings.subtitle(from, to);
    final note = [route, ?bestReason].join(' · ');
    final unit = [TaxiWaysStrings.toPlace(to), if (d.isEstimate) TaxiWaysStrings.estimateShort, if (cars > 1) TripStringsAlgoAa.cars(cars)].where((e) => e.isNotEmpty).join(' · ');
    final call = onCall;
    final chat = onWhatsApp;
    final shortlist = onShortlist;
    final card = PlainCard(
      margin: DS.gapInsets(l: 18, t: best ? 18 : 12, r: 18),
      border: best || shortlisted ? ListingTone.indigo.g2 : null,
      onTap: onTap,
      semanticsLabel: d.driverName,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (noReply)
            Padding(
              padding: DS.gapInsets(b: 8),
              child: Align(alignment: Alignment.centerRight, child: CalmChip(TripStringsShortlist.noReply, palette: ListingPalette.indigo, textSize: 11)),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TaxiArtTile(url: d.displayPhotoUrl, art: ListingArt.forVehicle(vehicle), featured: d.isFeatured),
              Gap.h(12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: DS.gh(8),
                      children: [
                        Text(d.driverName, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                        Text(price, style: Ink3D.text(18, FontWeight.w700, ListingTone.indigo.text, letterSpacing: 0)),
                      ],
                    ),
                    Text(info, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.4)),
                    if (unit.isNotEmpty) Text(unit, style: Ink3D.text(11.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                  ],
                ),
              ),
            ],
          ),
          Container(
            margin: DS.gapInsets(t: 10),
            padding: DS.sym(h: 12, v: 8),
            decoration: BoxDecoration(color: DesignColors.scaffold, borderRadius: DS.circular(12)),
            child: Text(note, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.body, letterSpacing: 0, height: 1.4)),
          ),
          if (call != null || chat != null || shortlist != null) ...[
            Gap.v(10),
            PillButtonRow(
              gap: 8,
              stackUnder: 220,
              children: [
                if (call != null)
                  GradientPillButton(
                    tone: ListingTone.indigo,
                    label: TaxiWaysStrings.call,
                    icon: Icons.call_rounded,
                    height: 48,
                    fontSize: _buttonText,
                    loading: callBusy,
                    onTap: call,
                  ),
                if (chat != null)
                  WhitePillButton(tone: ListingTone.forest, label: TaxiWaysStrings.whatsApp, height: 48, fontSize: _buttonText, onTap: chat),
                if (shortlist != null)
                  WhitePillButton(
                    tone: ListingTone.indigo,
                    label: shortlisted ? TripStringsShortlist.shortlisted : TripStringsShortlist.shortlist,
                    height: 48,
                    fontSize: _buttonText,
                    enabled: !shortlistBusy,
                    onTap: shortlist,
                  ),
              ],
            ),
          ],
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

  static const String _basedHere = 'Based here';
}

class WayBestBadge extends StatelessWidget {
  const WayBestBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 10, v: 4),
        decoration: BoxDecoration(color: DesignColors.brandRoyal, borderRadius: DS.circular(12)),
        child: Text(TaxiWaysStrings.bestWay, style: Ink3D.text(10.5, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0.4)),
      );
}
