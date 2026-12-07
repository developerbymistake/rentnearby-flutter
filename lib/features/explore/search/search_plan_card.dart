import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_strings.dart';
import '../../outings/page/sections/outing_cover.dart';
import '../../trip/data/trip_city_catalog.dart';

/// Plan / event card of the search results (mock `.se-plan`): cover (photo, else the art) with the kind badge, name,
/// place, then when on the left and going on the right, and the limits as one plain line.
class SearchPlanCard extends StatelessWidget {
  const SearchPlanCard({super.key, required this.outing, required this.onTap, this.placeLine});

  final Outing outing;
  final VoidCallback onTap;

  /// Null = the card's own place.
  final String? placeLine;

  static const Key photoKey = ValueKey('search_card_photo');
  static const Key kindKey = ValueKey('search_card_kind');

  // The city photo of the catalog already on the phone: no request per card.
  static String? _cityPhoto(int cityKey) {
    if (!Get.isRegistered<TripCityCatalog>()) return null;
    return (TripCityCatalog.to..warmFromDisk()).byKey(cityKey)?.cover;
  }

  // A ride card is drawn blue like a plan card (mock city.png); only its art is the bike.
  OutingKind get _look => outing.isRide ? OutingKind.plan : outing.kind;

  Widget _art() => DecoratedBox(
        decoration: BoxDecoration(gradient: OutingCover.gradientOf(OutingLook.tone(_look))),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned(
              right: DS.s(14),
              top: DS.s(8),
              child: Art3D(asset: FeedCard.artOf(outing), size: 96, shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.28),
            ),
          ],
        ),
      );

  // The card's cover URL, else the city photo, else the art (also while a photo loads or when it is gone).
  Widget _cover() {
    final urls = <String>{
      for (final u in [outing.coverUrl, _cityPhoto(outing.city.key)])
        if (u != null && u.isNotEmpty) u,
    }.toList();
    if (urls.isEmpty) return _art();
    return LayoutBuilder(builder: (context, box) {
      final cacheWidth = (box.maxWidth * MediaQuery.devicePixelRatioOf(context)).round();
      Widget chain(int i) => i >= urls.length
          ? _art()
          : CachedNetworkImage(
              key: i == 0 ? photoKey : null,
              imageUrl: urls[i],
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              memCacheWidth: cacheWidth,
              placeholder: (_, _) => _art(),
              errorWidget: (_, _, _) => chain(i + 1),
            );
      return ExcludeSemantics(child: chain(0));
    });
  }

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final place = placeLine ?? FeedCard.placeOf(o);
    final when = OutingFormat.when(o.when);
    final going = OutingFormat.goingLine(o);
    final tags = FeedCard.tagsOf(o);
    final kind = OutingStrings.wordCap(o.kind);
    return Semantics(
      button: true,
      label: '$kind. ${o.title}. $place. $when. $going${tags.map((t) => '. $t').join()}',
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: FlowLook.cardIdle()),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: DS.s(112),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _cover(),
                    Positioned(
                      left: DS.s(12),
                      top: DS.s(12),
                      child: Container(
                        key: kindKey,
                        padding: DS.sym(h: 11, v: 4),
                        decoration: BoxDecoration(color: o.isEvent ? ListingPalette.sunrise.text : Ink3D.title.withValues(alpha: Alpha.v55), borderRadius: DS.circular(14)),
                        child: Text(kind, style: Ink3D.text(12, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: DS.insets(l: 16, t: 13, r: 16, b: 15),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.titleStyle),
                    Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                    Gap.v(9),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: DS.gh(8),
                      runSpacing: DS.gv(2),
                      children: [
                        Text(when, style: Ink3D.text(13, FontWeight.w600, OutingLook.tagInk(_look), letterSpacing: 0)),
                        Text(going, style: Ink3D.text(13, FontWeight.w400, Ink3D.title, letterSpacing: 0)),
                      ],
                    ),
                    if (tags.isNotEmpty) ...[
                      Gap.v(3),
                      Text(tags.join(' · '), style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
