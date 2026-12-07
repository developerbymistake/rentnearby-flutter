import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../explore/widgets/rail_chevron.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_strings.dart';
import '../../outings/page/sections/outing_cover.dart';
import 'teleport_banner.dart';

/// Event poster of the Events Near You grid (mock `.evt`): spot or city photo, else bright colour and ferris wheel art;
/// date chip, title, place, going. A ride poster is the same tile with the bike art and the meeting place.
class EventPosterTile extends StatelessWidget {
  const EventPosterTile({
    super.key,
    required this.outing,
    this.onTap,
    this.showCity = false,
    this.place,
    this.art = ListingArt.ferrisWheel,
    this.artSize = 104,
    this.artTop = 26,
    this.clearChip = false,
    this.artKey,
    this.tapKey,
  });

  final Outing outing;
  final VoidCallback? onTap;

  /// The place line names the city (events from anywhere) instead of the venue.
  final bool showCity;

  /// Place line text; null takes the venue (or the city with [showCity]).
  final String? place;

  /// Drawn art of a tile without a photo, its size and its top when it clears the date chip.
  final String art;
  final double artSize;
  final double artTop;

  /// Ride poster: the art moves under the date chip when it would sit over it. The event poster keeps its design top.
  final bool clearChip;
  final Key? artKey;
  final Key? tapKey;

  static Key keyOf(String tripId) => ValueKey('event_poster_$tripId');
  static const Key photoScrimKey = ValueKey('event_poster_photo_scrim');
  static const Key tagKey = ValueKey('event_poster_tag');
  static const Key dateKey = ValueKey('event_poster_date');

  static String? tagOf(Outing o) => o.visibility == OutingVisibility.public ? null : OutingStrings.visibilityTag(o.visibility);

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
  /// [tagged] leaves room for a visibility tag that has to wrap under the date chip.
  static double heightOf(BuildContext context, double width, {bool tagged = false}) {
    final h = _measure(context);
    return math.max(DS.s(238), _headHeight(h, tagged: tagged) + DS.gv(14) + _textHeight(h));
  }

  /// From the top of the tile to the bottom of the date chip, and of a tag wrapped under it.
  static double _headHeight(double Function(TextStyle, int) h, {required bool tagged}) {
    final chip = DS.s(10) + DS.s(12) + h(dayStyle, 1) + h(monthStyle, 1) + h(timeStyle, 1);
    return tagged ? chip + DS.gv(6) + DS.s(6) + h(FeedCardFrame.chipStyle(Colors.white), 1) : chip;
  }

  /// The tallest block of title, place and going at the bottom of the tile.
  static double _textHeight(double Function(TextStyle, int) h) => DS.s(10) + h(titleStyle, 2) + 2 * (DS.gv(3) + h(lineStyle, 1));

  /// The design top of the art, or under the date chip when a narrow tile or a large text scale puts the art over it.
  static double artTopOf(BuildContext context, double width, (String, String, String)? date, {required double artSize, required double designTop}) {
    final top = DS.s(designTop);
    if (date == null) return top;
    final w = _measureWidth(context);
    final chipRight = DS.s(10) + DS.s(20) + [w(dayStyle, date.$1), w(monthStyle, date.$2), w(timeStyle, date.$3)].reduce(math.max);
    final artLeft = width - DS.s(10) - DS.s(artSize);
    if (artLeft >= chipRight) return top;
    return math.max(top, _headHeight(_measure(context), tagged: false) + DS.gv(6));
  }

  static double Function(TextStyle, String) _measureWidth(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    return (s, text) {
      final tp = TextPainter(text: TextSpan(text: text, style: base.merge(s)), textDirection: TextDirection.ltr, textScaler: scaler, maxLines: 1)..layout();
      final v = tp.width;
      tp.dispose();
      return v;
    };
  }

  static double Function(TextStyle, int) _measure(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    return (s, lines) {
      final tp = TextPainter(
        text: TextSpan(text: List.filled(lines, 'Ag').join('\n'), style: base.merge(s)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final v = tp.height;
      tp.dispose();
      return v;
    };
  }

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final place = (this.place ?? (showCity ? o.city.name : FeedCard.placeOf(o))).trim();
    final going = OutingStrings.going(o.goingCount);
    final date = dateOf(o);
    final colour = BrightCard.of(o.tripId);
    final tag = tagOf(o);
    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: '${OutingStrings.wordCap(o.kind)}. ${o.title}.${place.isEmpty ? '' : ' $place.'} ${OutingFormat.when(o.when)}. $going${tag == null ? '' : '. $tag'}',
        excludeSemantics: true,
        child: Tap3D(
          tapKey: tapKey ?? keyOf(o.tripId),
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
                Positioned.fill(child: _cover(o)),
                if (date != null || tag != null)
                  Positioned(
                    left: DS.s(10),
                    right: DS.s(10),
                    top: DS.s(10),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      spacing: DS.gh(6),
                      runSpacing: DS.gv(6),
                      children: [
                        if (date != null)
                          Container(
                            key: dateKey,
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
                          )
                        else
                          const SizedBox.shrink(),
                        if (tag != null)
                          Container(
                            key: tagKey,
                            padding: DS.sym(h: 10, v: 3),
                            decoration: BoxDecoration(color: HappeningLook.dateChip, borderRadius: DS.circular(12)),
                            child: Text(tag, maxLines: 1, style: FeedCardFrame.chipStyle(Colors.white)),
                          ),
                      ],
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

  static Widget _scrim(List<Color> colors, List<double> stops, {Key? key}) => DecoratedBox(
        key: key,
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: stops, colors: colors)),
      );

  Widget _cover(Outing o) => LayoutBuilder(builder: (context, box) {
        // A tall tile shows a 4:3 photo by its height, so the decode width follows the height.
        final cacheWidth = (math.max(box.maxWidth, box.maxHeight * 4 / 3) * MediaQuery.devicePixelRatioOf(context)).round();
        // The shade follows the real text, whatever the text scale.
        final textTop = (1 - _textHeight(_measure(context)) / box.maxHeight).clamp(0.0, 1.0);
        return OutingCover(
          kind: o.kind,
          height: box.maxHeight,
          photoUrl: o.coverUrl,
          cityKey: o.city.key,
          memCacheWidth: cacheWidth,
          fallback: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                right: DS.s(10),
                top: clearChip ? artTopOf(context, box.maxWidth, dateOf(o), artSize: artSize, designTop: artTop) : DS.s(artTop),
                child: ExcludeSemantics(
                  child: Art3D(key: artKey, asset: art, size: artSize, shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.3),
                ),
              ),
              _scrim(const [HappeningLook.scrimTop, HappeningLook.scrimBottom], const [0.45, 1]),
            ],
          ),
          loaded: (context, photo) => Stack(
            fit: StackFit.expand,
            children: [
              photo,
              _scrim(
                const [HappeningLook.photoScrimTop, HappeningLook.photoScrimText, HappeningLook.photoScrimBottom],
                [math.max(0, textTop - HappeningLook.photoScrimFade), textTop, 1],
                key: photoScrimKey,
              ),
            ],
          ),
        );
      });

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
