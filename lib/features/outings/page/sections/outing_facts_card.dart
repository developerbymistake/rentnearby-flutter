import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../design/design.dart';
import '../../list/outing_format.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../outing_page_strings.dart';
import 'outing_section_card.dart';

/// Opens the outing point in the phone's map app (the place row and the Location card).
abstract final class OutingMapLink {
  static Future<void> open(GeoPoint p) async {
    final geo = Uri.parse('geo:${p.latitude},${p.longitude}?q=${p.latitude},${p.longitude}');
    if (await canLaunchUrl(geo)) {
      await launchUrl(geo, mode: LaunchMode.externalApplication);
      return;
    }
    await launchUrl(Uri.parse('https://www.google.com/maps/search/?api=1&query=${p.latitude},${p.longitude}'), mode: LaunchMode.externalApplication);
  }
}

/// Facts card (mock `.facts`): when, where, seats | who. A chevron only where a tap does something (owner date row ->
/// edit, place row -> map).
class OutingFactsCard extends StatelessWidget {
  const OutingFactsCard({super.key, required this.page, this.onEditDates});

  final OutingPage page;
  final VoidCallback? onEditDates;

  static const Key dateKey = ValueKey('outing_fact_date');
  static const Key placeKey = ValueKey('outing_fact_place');
  static const Key seatsKey = ValueKey('outing_fact_seats');

  @override
  Widget build(BuildContext context) {
    final o = page.card;
    final when = OutingFormat.when(o.when);
    final place = o.isEvent ? (page.place?.name ?? o.placeName ?? o.city.name) : o.city.name;
    final point = page.point;
    final seats = OutingStrings.seatsLeft(o.kind, o.seatsLeft < 0 ? 0 : o.seatsLeft);
    final who = OutingStrings.whoLine(o.joinGender);
    final style = OutingFactRow.valueStyle;
    return Container(
      margin: DS.gapInsets(b: 14),
      padding: DS.sym(h: 6, v: 8),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(OutingLook.sectionRadius), boxShadow: OutingLook.sectionShadow),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          OutingFactRow(
            key: dateKey,
            icon: Icons.calendar_month_rounded,
            fill: OutingLook.factDate,
            onTap: onEditDates,
            semanticsLabel: when,
            children: [Text(when, style: style)],
          ),
          OutingFactRow(
            key: placeKey,
            icon: Icons.place_rounded,
            fill: OutingLook.factPlace,
            onTap: point == null ? null : () => OutingMapLink.open(point),
            semanticsLabel: point == null ? place : '$place. ${OutingPageStrings.openMap}',
            children: [Text(place, style: style)],
          ),
          OutingFactRow(
            key: seatsKey,
            icon: Icons.groups_rounded,
            fill: OutingLook.factPeople,
            semanticsLabel: '$seats, $who',
            children: [
              Text(seats, style: style),
              Padding(padding: DS.sym(h: 4), child: Text('|', style: Ink3D.text(16, FontWeight.w400, Ink3D.soft, letterSpacing: 0))),
              Text(who, style: style),
            ],
          ),
        ],
      ),
    );
  }
}

/// Details card (mock `.card3` + `p`): the About text as written by the owner.
class OutingDetailsCard extends StatelessWidget {
  const OutingDetailsCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => OutingSectionCard(
        title: OutingStrings.details,
        child: Text(text, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.55, letterSpacing: 0)),
      );
}
