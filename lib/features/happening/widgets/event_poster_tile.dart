import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../explore/widgets/rail_chevron.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_strings.dart';
import 'teleport_banner.dart';

/// Event poster of the Events Near You grid (mock `.evt`): bright colour, ferris wheel art, date chip, title, place, going.
class EventPosterTile extends StatelessWidget {
  const EventPosterTile({super.key, required this.outing, this.onTap, this.showCity = false});

  final Outing outing;
  final VoidCallback? onTap;

  /// The place line names the city (events from anywhere) instead of the venue.
  final bool showCity;

  static Key keyOf(String tripId) => ValueKey('event_poster_$tripId');

  static TextStyle get titleStyle => FeedCardFrame.titleStyle.copyWith(color: Colors.white);
  static TextStyle get lineStyle => FeedCardFrame.lineStyle.copyWith(color: Colors.white);
  static TextStyle get dayStyle => FeedCardFrame.titleStyle.copyWith(color: Colors.white, height: 1.15);
  static TextStyle get monthStyle => FeedCardFrame.chipStyle(ExploreLook.activeDot).copyWith(letterSpacing: 0.8, height: 1.15);
  static TextStyle get timeStyle => FeedCardFrame.chipStyle(Colors.white).copyWith(fontWeight: FontWeight.w400, height: 1.15);

  /// (day number, short month upper case, time) of an event; null for a card without an event time.
  static (String, String, String)? dateOf(Outing o) {
    final w = o.when;
    if (w is! OutingAt) return null;
    final parts = OutingFormat.dayLong(w.eventAt.toLocal()).split(' ');
    return (parts.first, parts.last.toUpperCase(), OutingFormat.time(w.eventAt));
  }

  /// Mock height 238, taller when the text scale needs it (date chip on top, 2-line title and 2 lines at the bottom).
  static double heightOf(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    double h(TextStyle s, int lines) {
      final tp = TextPainter(
        text: TextSpan(text: List.filled(lines, 'Ag').join('\n'), style: base.merge(s)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final v = tp.height;
      tp.dispose();
      return v;
    }

    final chip = DS.s(10) + DS.s(12) + h(dayStyle, 1) + h(monthStyle, 1) + h(timeStyle, 1);
    final text = DS.s(10) + h(titleStyle, 2) + 2 * (DS.gv(3) + h(lineStyle, 1));
    return math.max(DS.s(238), chip + DS.gv(14) + text);
  }

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final place = (showCity ? o.city.name : FeedCard.placeOf(o)).trim();
    final going = OutingStrings.going(o.goingCount);
    final date = dateOf(o);
    final colour = BrightCard.of(o.tripId);
    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: '${OutingStrings.wordCap(o.kind)}. ${o.title}.${place.isEmpty ? '' : ' $place.'} ${OutingFormat.when(o.when)}. $going',
        excludeSemantics: true,
        child: Tap3D(
          tapKey: keyOf(o.tripId),
          onTap: onTap ?? () => OutingNav.openPage(o.tripId),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              gradient: colour.gradient,
              borderRadius: DS.circular(17),
              boxShadow: colour.shadow,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: DS.s(10),
                  top: DS.s(26),
                  child: const ExcludeSemantics(
                    child: Art3D(asset: ListingArt.ferrisWheel, size: 104, shadowOffset: Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.3),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.45, 1],
                      colors: [HappeningLook.scrimTop, HappeningLook.scrimBottom],
                    ),
                  ),
                ),
                if (date != null)
                  Positioned(
                    left: DS.s(10),
                    top: DS.s(10),
                    child: Container(
                      padding: DS.insets(l: 10, t: 6, r: 10, b: 6),
                      decoration: BoxDecoration(color: HappeningLook.dateChip, borderRadius: DS.circular(12)),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(date.$1, maxLines: 1, style: dayStyle),
                          Text(date.$2, maxLines: 1, style: monthStyle),
                          Text(date.$3, maxLines: 1, style: timeStyle),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  left: DS.s(11),
                  right: DS.s(8),
                  bottom: DS.s(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle.copyWith(height: 1.2)),
                      if (place.isNotEmpty) _line(Icons.place_rounded, place),
                      _line(Icons.people_alt_rounded, going),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text) => Padding(
        padding: EdgeInsets.only(top: DS.gv(3)),
        child: Row(
          children: [
            Icon(icon, size: DS.s(13), color: Colors.white),
            SizedBox(width: DS.gh(4)),
            Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: lineStyle)),
          ],
        ),
      );
}
