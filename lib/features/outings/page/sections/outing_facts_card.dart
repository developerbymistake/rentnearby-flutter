import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../design/design.dart';
import '../../../../widgets/empty_section_line.dart';
import '../../../rides/ride_strings.dart';
import '../../list/outing_format.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../outing_page_strings.dart';
import 'outing_section_card.dart';

/// A tap on the dates opens the phone's calendar page with the event filled in. A rough window has no dates to add.
abstract final class OutingCalendarLink {
  static const Duration eventLength = Duration(hours: 2);

  static Uri? uriOf(Outing o, String place) {
    String day(DateTime d) => '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
    String time(DateTime d) => '${day(d)}T${d.hour.toString().padLeft(2, '0')}${d.minute.toString().padLeft(2, '0')}00Z';
    final w = o.when;
    final dates = switch (w) {
      OutingExact() => '${day(w.start)}/${day(DateTime(w.end.year, w.end.month, w.end.day + 1))}',
      OutingAt() => '${time(w.eventAt.toUtc())}/${time(w.eventAt.toUtc().add(eventLength))}',
      _ => null,
    };
    if (dates == null) return null;
    return Uri.https('calendar.google.com', '/calendar/render', {'action': 'TEMPLATE', 'text': o.title, 'dates': dates, 'location': place});
  }

  static VoidCallback? of(Outing o, String place) {
    final uri = uriOf(o, place);
    return uri == null ? null : () => launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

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
/// edit, place row -> map). A ride shows "Meet at" (opens the meeting point) and "Ride to" (frame 10).
class OutingFactsCard extends StatelessWidget {
  const OutingFactsCard({super.key, required this.page, this.onEditDates, this.onMeet});

  final OutingPage page;
  final VoidCallback? onEditDates;
  final void Function(OutingMeet meet)? onMeet;

  static const Key dateKey = ValueKey('outing_fact_date');
  static const Key placeKey = ValueKey('outing_fact_place');
  static const Key rideToKey = ValueKey('outing_fact_ride_to');
  static const Key seatsKey = ValueKey('outing_fact_seats');

  @override
  Widget build(BuildContext context) {
    final o = page.card;
    final when = OutingFormat.factWhen(o);
    final meet = o.isRide || o.isEvent ? page.meet : null;
    final meetName = meet?.name ?? o.meetName;
    final place = o.isRide
        ? RideStrings.meetAt(meetName ?? o.cityLine)
        : (o.isEvent ? (meet?.name ?? page.place?.name ?? o.placeName ?? o.city.name) : o.cityLine);
    final landmark = o.isEvent ? meet?.landmark : null;
    final point = meet?.point ?? page.point;
    final onPlace = meet != null && onMeet != null ? () => onMeet!(meet) : (point == null ? null : () => OutingMapLink.open(point));
    final rideTo = RideStrings.rideTo(o.cityLine);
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
            onTap: onEditDates ?? OutingCalendarLink.of(o, o.isRide ? (meetName ?? o.cityLine) : place),
            semanticsLabel: when,
            children: [Text(when, style: style)],
          ),
          OutingFactRow(
            key: placeKey,
            icon: Icons.place_rounded,
            fill: OutingLook.factPlace,
            onTap: onPlace,
            semanticsLabel: onPlace == null ? place : '$place. ${OutingPageStrings.openMap}',
            children: [
              if (landmark == null)
                Text(place, style: style)
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(place, style: style),
                    Text(landmark, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                  ],
                ),
            ],
          ),
          if (o.isRide)
            OutingFactRow(
              key: rideToKey,
              icon: Icons.flag_rounded,
              fill: OutingLook.factPlace,
              semanticsLabel: rideTo,
              children: [Text(rideTo, style: style)],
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

/// Details card (mock `.card3` + `p`): the About text as written by the owner, or one line when there is none.
class OutingDetailsCard extends StatelessWidget {
  const OutingDetailsCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => OutingSectionCard(
        title: OutingStrings.details,
        child: text.isEmpty
            ? const EmptySectionLine(OutingStrings.noDetails, padding: EdgeInsets.zero)
            : Text(text, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.55, letterSpacing: 0)),
      );
}
