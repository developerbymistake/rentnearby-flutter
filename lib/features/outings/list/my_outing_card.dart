import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/sections/outing_cover.dart';
import '../../rides/ride_strings.dart';
import 'outing_cards.dart';
import 'outing_format.dart';

/// Photo card of My Trips / My Events: city photo or drawing with kind, status tags, title and place; white footer with
/// the date text, "N going" and a chevron. Grows with the text.
class MyOutingCard extends StatelessWidget {
  const MyOutingCard({super.key, required this.outing, this.kindLabel, this.tags, this.place, this.date});

  final Outing outing;

  final String? kindLabel;
  final List<String>? tags;
  final String? place;
  final String? date;

  static const double radius = 26;
  static const double photoHeight = 150;
  static const double skeletonHeight = 200;

  static const Key photoKey = ValueKey('my_outing_photo');
  static const Key requestsKey = ValueKey('my_outing_requests');

  /// Every tag of the card except the kind (top left) and the going count (footer).
  static List<String> tagsOf(Outing o) {
    final all = OutingListCard.chipsOf(o);
    final going = OutingStrings.going(o.goingCount);
    return [for (final t in all.skip(1)) if (t != going) t];
  }

  /// An event's place is on the photo, so its footer keeps only the date and time.
  static String dateOf(Outing o) => o.when is OutingAt && !o.isCompleted ? OutingFormat.when(o.when) : OutingFormat.cardLine(o);

  static String placeOf(Outing o) {
    final place = (o.placeName ?? '').trim();
    final meet = (o.meetName ?? '').trim();
    if (o.isRide && meet.isNotEmpty) return RideStrings.meetAt(meet);
    return o.isEvent && place.isNotEmpty ? place : o.cityLine;
  }

  static List<Shadow> get _textShadow => [Shadow(color: Colors.black.withValues(alpha: Alpha.v30), offset: const Offset(0, 2), blurRadius: 8)];

  static TextStyle _onPhoto(double size, FontWeight weight) => Ink3D.text(size, weight, Colors.white, letterSpacing: 0).copyWith(shadows: _textShadow);

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(radius), boxShadow: OutingLook.sectionShadow),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [_photo(), _footer()],
        ),
      );

  Widget _photo() {
    final tags = this.tags ?? tagsOf(outing);
    return Stack(
      key: photoKey,
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: OutingCover(kind: outing.kind, height: DS.s(photoHeight), cityKey: outing.city.key, photoUrl: outing.spotPhotoUrl)),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(photoHeight)),
          child: Padding(
            padding: DS.insets(l: 14, t: 12, r: 14, b: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _pill(kindLabel ?? OutingStrings.wordCap(outing.kind), Colors.white, Ink3D.text(11, FontWeight.w600, OutingLook.tagInk(OutingKind.plan), letterSpacing: 0)),
                    Gap.h(8),
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        spacing: DS.gh(6),
                        runSpacing: DS.gv(6),
                        children: [for (final t in tags) _pill(t, Colors.white.withValues(alpha: Alpha.v24), _onPhoto(11, FontWeight.w600))],
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: DS.insets(l: 2, t: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(outing.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: _onPhoto(18, FontWeight.w700)),
                      Text(place ?? placeOf(outing), maxLines: 1, overflow: TextOverflow.ellipsis, style: _onPhoto(13, FontWeight.w400)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer() => Padding(
        padding: DS.sym(h: 16, v: 11),
        child: Row(
          children: [
            Expanded(child: Text(date ?? dateOf(outing), maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.title, letterSpacing: 0))),
            if (!outing.isCompleted) ...[
              Gap.h(10),
              if ((outing.waitingRequests ?? 0) > 0) _withRequests(outing.waitingRequests!) else _going(),
            ],
            Gap.h(8),
            Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
          ],
        ),
      );

  Widget _going() =>
      _pill(OutingStrings.going(outing.goingCount), OutingLook.tagFill(OutingKind.plan), Ink3D.text(11, FontWeight.w600, OutingLook.tagInk(OutingKind.plan), letterSpacing: 0));

  Widget _withRequests(int n) => Builder(
        builder: (context) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.45),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: DS.gh(8),
            runSpacing: DS.gv(6),
            children: [
              _pill(OutingStrings.requestsCount(n), OutingLook.requestsFill, Ink3D.text(11, FontWeight.w600, OutingLook.requestsInk, letterSpacing: 0), key: requestsKey),
              _going(),
            ],
          ),
        ),
      );

  static Widget _pill(String text, Color fill, TextStyle style, {Key? key}) => Container(
        key: key,
        padding: DS.sym(h: 11, v: 4),
        decoration: BoxDecoration(color: fill, borderRadius: DS.circular(14)),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
      );
}
