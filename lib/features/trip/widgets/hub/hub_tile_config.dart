import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../config/app_routes.dart';
import '../../../../controllers/tab_config_controller.dart';
import '../../../outings/outing_route_names.dart';
import '../../trip_strings_hub.dart';
import 'hub_art.dart';

enum HubTileStatus { live, soon, off }

enum HubTileSide { textLeft, textRight }

class HubArtItem {
  const HubArtItem(this.asset, this.size, {this.left, this.right, this.top, this.bottom, this.flipX = false});

  final String asset;
  final double size;
  final double? left;
  final double? right;
  final double? top;
  final double? bottom;
  final bool flipX;
}

class HubTileConfig {
  const HubTileConfig({
    required this.id,
    required this.line,
    required this.title,
    required this.side,
    required this.c1,
    required this.c2,
    required this.text,
    required this.art,
    required this.status,
    this.textWidthFactor = 0.52,
    this.route,
    this.artReach = 30,
    this.shrinkArtWhenNarrow = false,
  });

  final String id;
  final String line;
  final String title;
  final HubTileSide side;
  final Color c1;
  final Color c2;
  final Color text;
  final double textWidthFactor;
  final List<HubArtItem> art;
  final HubTileStatus status;
  final String? route;
  // How far art may spill past its box towards the text before it is clipped.
  final double artReach;
  final bool shrinkArtWhenNarrow;
}

abstract final class HubTiles {
  static const String plansId = 'plans';
  static const String eventsId = 'events';

  static final List<HubTileConfig> all = [
    const HubTileConfig(
      id: plansId,
      line: TripStringsHub.whereLine,
      title: TripStringsHub.whereTitle,
      side: HubTileSide.textLeft,
      c1: DesignColors.brandTint,
      c2: DesignColors.brandLine,
      text: DesignColors.brandNavy,
      status: HubTileStatus.live,
      textWidthFactor: 0.46,
      route: OutingRouteNames.plansHub,
      art: [HubArtItem(HubArt.travelingCouple, 190, right: -8, bottom: 0)],
    ),
    HubTileConfig(
      id: eventsId,
      line: TripStringsHub.eventLine,
      title: TripStringsHub.eventTitle,
      side: HubTileSide.textRight,
      c1: ListingPalette.sunrise.tint,
      c2: ListingPalette.sunrise.line,
      text: DesignColors.amberTagText,
      status: HubTileStatus.live,
      textWidthFactor: 0.46,
      route: OutingRouteNames.eventsHub,
      art: const [HubArtItem(ListingArt.ferrisWheel, 165, left: -4, bottom: 4)],
    ),
    const HubTileConfig(
      id: 'groups',
      line: TripStringsHub.groupsLine,
      title: TripStringsHub.groupsTitle,
      side: HubTileSide.textLeft,
      c1: Color(0xFFFFF0E6),
      c2: Color(0xFFFFD3B8),
      text: Color(0xFF8A3B12),
      status: HubTileStatus.live,
      textWidthFactor: 0.46,
      route: OutingRouteNames.feed,
      art: [HubArtItem(HubArt.buddies, 190, right: -12, bottom: 0)],
    ),
    const HubTileConfig(
      id: 'taxi',
      line: TripStringsHub.taxiLine,
      title: TripStringsHub.taxiTitle,
      side: HubTileSide.textRight,
      c1: Color(0xFFFFF6D6),
      c2: Color(0xFFFFE08A),
      text: Color(0xFF6B4A00),
      status: HubTileStatus.live,
      textWidthFactor: 0.31,
      route: AppRoutes.taxiBrowse,
      art: [HubArtItem(HubArt.yellowTaxi, 205, left: -14, bottom: 0)],
    ),
    const HubTileConfig(
      id: 'stays',
      line: TripStringsHub.staysLine,
      title: TripStringsHub.staysTitle,
      side: HubTileSide.textLeft,
      c1: Color(0xFFE6F6E8),
      c2: Color(0xFFBFE5C6),
      text: Color(0xFF1B5E20),
      status: HubTileStatus.live,
      textWidthFactor: 0.31,
      route: AppRoutes.stayBrowse,
      artReach: 90,
      shrinkArtWhenNarrow: true,
      art: [
        HubArtItem(HubArt.camping, 165, right: 64, bottom: 6),
        HubArtItem(HubArt.childStay, 190, right: -42, bottom: 0),
      ],
    ),
    const HubTileConfig(
      id: 'rentals',
      line: TripStringsHub.rentalsLine,
      title: TripStringsHub.rentalsTitle,
      side: HubTileSide.textRight,
      c1: Color(0xFFFFE7EF),
      c2: Color(0xFFFFC4D8),
      text: Color(0xFF8C1747),
      textWidthFactor: 0.46,
      status: HubTileStatus.soon,
      art: [HubArtItem(HubArt.rentals, 190, left: -12, bottom: 0)],
    ),
    const HubTileConfig(
      id: 'adventures',
      line: TripStringsHub.adventuresLine,
      title: TripStringsHub.adventuresTitle,
      side: HubTileSide.textLeft,
      c1: Color(0xFFE3F8F5),
      c2: Color(0xFFB8EAE2),
      text: Color(0xFF0B5A52),
      textWidthFactor: 0.46,
      status: HubTileStatus.soon,
      art: [HubArtItem(HubArt.adventure, 190, right: -8, bottom: 0)],
      shrinkArtWhenNarrow: true,
    ),
    const HubTileConfig(
      id: 'guide',
      line: TripStringsHub.guideLine,
      title: TripStringsHub.guideTitle,
      side: HubTileSide.textRight,
      c1: Color(0xFFFFF4DD),
      c2: Color(0xFFFFDDA0),
      text: Color(0xFF6B3A00),
      textWidthFactor: 0.40,
      status: HubTileStatus.soon,
      art: [
        HubArtItem(HubArt.trekking, 190, left: -49, bottom: 0),
        HubArtItem(HubArt.guide, 190, left: 52, bottom: 0),
      ],
    ),
  ];

  static List<HubTileConfig> visible() {
    final tabs = Get.isRegistered<TabConfigController>() ? TabConfigController.to : null;
    bool on(HubTileConfig t) => switch (t.id) {
          'stays' => tabs?.isStaysActive ?? true,
          'taxi' => tabs?.isTaxiActive ?? true,
          _ => true,
        };
    return [
      for (final t in all)
        if (t.status != HubTileStatus.off && on(t)) t,
    ];
  }
}
