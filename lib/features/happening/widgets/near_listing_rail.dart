import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_routes.dart';
import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../people/near/people_near_rail.dart';
import '../../taxi/guest/taxi_navigation.dart';
import '../nearby_rails.dart';

class NearListingRail extends StatelessWidget {
  const NearListingRail({super.key, required this.title, required this.rail, required this.emptyLine, required this.failedLine});

  final String title;
  final NearRail rail;
  final String emptyLine;
  final String failedLine;

  static Key cardKey(String id) => ValueKey('near_listing_$id');

  static void _open(NearListing item) {
    if (item.kind == NearKind.taxi) {
      TaxiNavigation.openDetail(item.id);
    } else {
      Get.toNamed(AppRoutes.stayDetail, arguments: {'id': item.id});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (rail.state == NearRailState.hidden) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        TitleRow3D(title: title),
        switch (rail.state) {
          NearRailState.loading => _loading(context),
          NearRailState.failed => EmptySectionLine(failedLine),
          _ => rail.items.isEmpty ? EmptySectionLine(emptyLine) : _cards(context),
        },
      ],
    );
  }

  Widget _loading(BuildContext context) {
    final width = DS.s(RailCard.width);
    final height = RailCard.compactHeightOf(context);
    return PeopleRail.list(
      cardWidth: width,
      cardHeight: height,
      count: 2,
      itemBuilder: (_, _) => SkeletonBox(width: width, height: height, borderRadius: DS.br(CardRadius.tile)),
    );
  }

  Widget _cards(BuildContext context) {
    final items = rail.items;
    final width = DS.s(RailCard.width);
    final anyPlace = items.any((e) => e.place.isNotEmpty);
    final anyFacts = items.any((e) => e.facts.isNotEmpty);
    final height = RailCard.compactHeightOf(context, location: anyPlace, facts: anyFacts);
    final placeBlock = RailCard.locationBlockOf(context);
    final factsBlock = RailCard.factsBlockOf(context);
    final factsHeight = RailCard.factsHeightOf(context);
    return PeopleRail.list(
      cardWidth: width,
      cardHeight: height,
      count: items.length,
      itemBuilder: (_, i) {
        final item = items[i];
        return SizedBox(
          key: cardKey(item.id),
          width: width,
          height: height,
          child: RailCard(
            title: item.title,
            titleMaxLines: 1,
            factsHeight: factsHeight,
            photoExtent: DS.s(RailCard.photoHeight) +
                (anyPlace && item.place.isEmpty ? placeBlock : 0) +
                (anyFacts && item.facts.isEmpty ? factsBlock : 0),
            thumbnailUrl: item.thumbnailUrl,
            tagLabel: item.tag,
            locationLabel: item.place,
            facts: item.facts,
            priceCaption: item.priceCaption,
            priceValue: item.priceValue,
            priceUnit: item.priceUnit,
            noPriceLabel: item.noPriceLabel,
            isFeatured: item.featured,
            fallbackAsset: item.art,
            onTap: () => _open(item),
          ),
        );
      },
    );
  }
}
