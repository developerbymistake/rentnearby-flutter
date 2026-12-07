import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../list/outing_format.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/outing_page_strings.dart';
import '../page/sections/outing_cover.dart';
import '../../rides/ride_strings.dart';
import '../../trip/widgets/hub/hub_art.dart';

/// Feed card (mock `.fcard`): cover 104 with the kind badge and the 3D art, then name, place and two chips (when,
/// going and seats). `locked` = the T1 card of another city (grey cover, lock art, "Locked").
class FeedCard extends StatelessWidget {
  const FeedCard({super.key, required this.outing, required this.onTap, this.coverHeight, this.width});

  final Outing outing;
  final VoidCallback onTap;

  /// Logical pixels (pass `DS.s(...)`); null = the feed cover `DS.s(104)`.
  final double? coverHeight;

  /// Fixed card width for a horizontal rail; null = the width of the parent.
  final double? width;

  static String placeOf(Outing o) {
    if (o.isEvent) return (o.placeName ?? '').isEmpty ? o.city.name : o.placeName!;
    final meet = (o.meetName ?? '').trim();
    if (o.isRide && meet.isNotEmpty) return RideStrings.meetAt(meet);
    return o.spot?.name ?? o.city.name;
  }

  /// Drawn art when there is no photo: the bike only as a ride's fallback.
  static String artOf(Outing o) => switch (o.kind) {
        OutingKind.event => ListingArt.ferrisWheel,
        OutingKind.ride => HubArt.motorcycle,
        OutingKind.plan => ListingArt.mountain,
      };

  static List<String> chipsOf(Outing o) => [OutingFormat.when(o.when), OutingFormat.goingLine(o), ...tagsOf(o)];

  /// Audience and visibility, only when the outing is limited.
  static List<String> tagsOf(Outing o) => [
        if (o.joinGender != JoinGender.anyone) OutingStrings.whoLine(o.joinGender),
        if (o.visibility != OutingVisibility.public) OutingStrings.visibilityTag(o.visibility),
      ];

  /// Height of the card of [o] at [width] and the current text scale, for fixed-height rails.
  static double heightOf(BuildContext context, Outing o, {required double width, double? coverHeight}) =>
      FeedCardFrame.heightOf(context, width: width, title: o.title, line: placeOf(o), chips: chipsOf(o), coverHeight: coverHeight);

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final place = placeOf(o);
    final when = OutingFormat.when(o.when);
    final going = OutingFormat.goingLine(o);
    final tags = tagsOf(o).map((t) => '. $t').join();
    final card = RepaintBoundary(
      child: Semantics(
        button: true,
        label: '${OutingStrings.wordCap(o.kind)}. ${o.title}. $place. $when. $going$tags',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: FeedCardFrame(
            badge: OutingStrings.wordCap(o.kind),
            gradient: OutingCover.gradientOf(OutingLook.tone(o.kind)),
            art: artOf(o),
            cover: (drawn) => LayoutBuilder(
              builder: (context, box) => OutingCover(
                kind: o.kind,
                height: box.maxHeight,
                photoUrl: o.coverUrl,
                cityKey: o.city.key,
                fallback: drawn,
                memCacheWidth: (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round(),
              ),
            ),
            title: o.title,
            line: place,
            chips: chipsOf(o),
            coverHeight: coverHeight,
          ),
        ),
      ),
    );
    final w = width;
    return w == null ? card : SizedBox(width: w, child: card);
  }
}

/// The T1 teaser of events in other cities for a free user: no data of another city is on the phone, so the card
/// only says they exist and opens Plus.
class FeedLockedCard extends StatelessWidget {
  const FeedLockedCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '${OutingPageStrings.otherCityEvents}. ${OutingPageStrings.locked}',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: FeedCardFrame(
            badge: OutingStrings.wordCap(OutingKind.event),
            gradient: OutingCover.skeletonGradient,
            art: ListingArt.locked,
            title: OutingPageStrings.otherCityEvents,
            line: OutingPageStrings.travelModeSub,
            lineMaxLines: 2,
            chips: const [OutingStrings.tagLocked],
          ),
        ),
      );
}

class FeedCardFrame extends StatelessWidget {
  const FeedCardFrame({super.key, required this.badge, required this.gradient, required this.art, required this.title, required this.line, required this.chips, this.coverHeight, this.cover, this.lineMaxLines = 1});

  final String badge;
  final Gradient gradient;
  final String art;
  final String title;
  final String line;
  final int lineMaxLines;
  final List<String> chips;

  /// Logical pixels; null = `DS.s(104)`.
  final double? coverHeight;

  /// Puts a photo over the drawn colour and art; null = the drawing alone.
  final Widget Function(Widget drawn)? cover;

  static TextStyle get titleStyle => Ink3D.text(16.5, FontWeight.w700, Ink3D.title, letterSpacing: 0);
  static TextStyle get lineStyle => Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0);
  static TextStyle chipStyle(Color ink) => Ink3D.text(11, FontWeight.w600, ink, letterSpacing: 0);

  /// Laid-out height of a frame with this text at [width] (same styles, paddings and chip wrap as [build]).
  static double heightOf(BuildContext context, {required double width, required String title, required String line, required List<String> chips, double? coverHeight}) {
    final scaler = MediaQuery.textScalerOf(context);
    final dts = DefaultTextStyle.of(context);
    final bold = MediaQuery.boldTextOf(context);
    final heightBehavior = dts.textHeightBehavior ?? DefaultTextHeightBehavior.maybeOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    final pad = DS.sym(h: 16, v: 12);
    final chipPad = DS.sym(h: 10, v: 3);
    final room = math.max(0.0, width - pad.horizontal);
    Size laid(String text, TextStyle style, int? lines, double maxWidth) {
      var s = dts.style.merge(style);
      if (bold) s = s.merge(const TextStyle(fontWeight: FontWeight.bold));
      final tp = TextPainter(
        text: TextSpan(text: text, style: s),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: lines,
        ellipsis: lines == null ? null : '…',
        locale: locale,
        textHeightBehavior: heightBehavior,
      )..layout(maxWidth: math.max(0.0, maxWidth));
      final size = tp.size;
      tp.dispose();
      return size;
    }

    var chipsH = 0.0;
    var rowW = 0.0;
    var rowH = 0.0;
    var rows = 0;
    for (final c in chips) {
      final t = laid(c, chipStyle(Ink3D.title), null, room - chipPad.horizontal);
      final w = math.min(room, t.width + chipPad.horizontal);
      final h = t.height + chipPad.vertical;
      if (rows > 0 && rowW + DS.gh(6) + w > room) {
        chipsH += rowH + DS.gv(6);
        rowW = w;
        rowH = h;
      } else {
        rowW += (rows > 0 ? DS.gh(6) : 0) + w;
        rowH = math.max(rowH, h);
        if (rows == 0) rows = 1;
      }
    }
    chipsH += rowH;
    return (coverHeight ?? DS.s(104)) + pad.vertical + laid(title, titleStyle, 2, room).height + laid(line, lineStyle, 1, room).height + DS.gv(8) + chipsH;
  }

  @override
  Widget build(BuildContext context) {
    final ink = OutingLook.tagInk(OutingKind.plan);
    final drawn = DecoratedBox(
      decoration: BoxDecoration(gradient: gradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: DS.s(14),
            top: DS.s(8),
            child: ExcludeSemantics(child: Art3D(asset: art, size: 96, shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.28)),
          ),
        ],
      ),
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(22), boxShadow: FlowLook.cardIdle()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: coverHeight ?? DS.s(104),
            child: Stack(
              fit: StackFit.expand,
              children: [
                cover?.call(drawn) ?? drawn,
                Positioned(
                  left: DS.s(12),
                  top: DS.s(12),
                  child: Container(
                    padding: DS.sym(h: 10, v: 3),
                    decoration: BoxDecoration(color: Ink3D.title.withValues(alpha: Alpha.v55), borderRadius: DS.circular(12)),
                    child: Text(badge, style: Ink3D.text(11, FontWeight.w700, Colors.white, letterSpacing: 0)),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: DS.sym(h: 16, v: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
                Text(line, maxLines: lineMaxLines, overflow: TextOverflow.ellipsis, style: lineStyle),
                Gap.v(8),
                Wrap(
                  spacing: DS.gh(6),
                  runSpacing: DS.gv(6),
                  children: [
                    for (final c in chips)
                      Container(
                        padding: DS.sym(h: 10, v: 3),
                        decoration: BoxDecoration(color: OutingLook.tagFill(OutingKind.plan), borderRadius: DS.circular(12)),
                        child: Text(c, style: chipStyle(ink)),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
