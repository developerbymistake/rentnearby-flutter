import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile_config.dart';
import 'package:flutter/material.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hub order: CREATE TRIP, CREATE EVENT, JOIN A TRIP, TAXI, STAYS, then the coming soon tiles', () {
    final v = HubTiles.visible();
    expect(v.map((t) => t.id).toList(), ['plans', 'events', 'groups', 'taxi', 'stays', 'rentals', 'adventures', 'guide']);
    expect(v.where((t) => t.status == HubTileStatus.live).map((t) => t.id).toList(), ['plans', 'events', 'groups', 'taxi', 'stays']);
    expect(v.firstWhere((t) => t.id == 'plans').route, OutingRouteNames.plansHub);
    expect(v.firstWhere((t) => t.id == 'events').route, OutingRouteNames.eventsHub);
    expect(v.where((t) => t.status == HubTileStatus.soon).map((t) => t.id).toList(), ['rentals', 'adventures', 'guide']);
    expect(v.firstWhere((t) => t.id == 'stays').route, AppRoutes.stayBrowse);
    expect(v.firstWhere((t) => t.id == 'taxi').route, AppRoutes.taxiBrowse);
    expect(v.firstWhere((t) => t.id == 'groups').route, OutingRouteNames.feed);
  });

  test('plans, events, stays, taxi and rent a bike tiles carry the mock copy', () {
    HubTileConfig tile(String id) => HubTiles.all.firstWhere((t) => t.id == id);
    expect(tile('plans').line, 'Pick a city or spot and plan your journey');
    expect(tile('plans').title, 'CREATE TRIP');
    expect(tile('events').line, 'A meetup in your city');
    expect(tile('events').title, 'CREATE EVENT');
    expect(tile('events').c1, ListingPalette.sunrise.tint);
    expect(tile('events').c2, ListingPalette.sunrise.line);
    expect(tile('stays').line, 'Homestays, villas and more');
    expect(tile('stays').title, 'STAYS');
    expect(tile('taxi').line, 'Local taxis for your trip');
    expect(tile('taxi').title, 'TAXI');
    expect(tile('rentals').line, 'Bikes and scooters');
    expect(tile('rentals').title, 'RENT A BIKE');
  });

  test('tile sides: the text of trip, join and stays is left, the rest right, so the first six alternate', () {
    expect({for (final t in HubTiles.all) t.id: t.side}, {
      'plans': HubTileSide.textLeft,
      'events': HubTileSide.textRight,
      'groups': HubTileSide.textLeft,
      'taxi': HubTileSide.textRight,
      'stays': HubTileSide.textLeft,
      'rentals': HubTileSide.textRight,
      'adventures': HubTileSide.textRight,
      'guide': HubTileSide.textRight,
    });
    final first = HubTiles.all.take(6).map((t) => t.side).toList();
    for (var i = 1; i < first.length; i++) {
      expect(first[i], isNot(first[i - 1]), reason: 'tile $i');
    }
  });

  test('mirrored art keeps its mock offsets and is not cut', () {
    HubTileConfig tile(String id) => HubTiles.all.firstWhere((t) => t.id == id);
    expect(tile('groups').art.single.right, -12);
    expect(tile('taxi').art.single.left, -14);
    expect(tile('adventures').art.single.left, -8);
    expect([for (final a in tile('stays').art) (a.left, a.right)], [(null, 40), (null, -66)]);
    for (final t in HubTiles.all.where((t) => t.side == HubTileSide.textLeft)) {
      for (final a in t.art) {
        expect(a.left, isNull, reason: t.id);
        expect(-a.right!, lessThanOrEqualTo(t.artReach), reason: t.id);
      }
    }
  });

  test('groups tile carries its copy and art', () {
    final groups = HubTiles.all.firstWhere((t) => t.id == 'groups');
    expect(groups.line, "Join others' trips and events");
    expect(groups.title, 'JOIN A TRIP');
    expect(groups.art.map((a) => a.asset).toList(), [HubArt.buddies]);
  });

  test('each tile shows its mock picture', () {
    final art = {for (final t in HubTiles.all) t.id: t.art.map((a) => a.asset).toList()};
    expect(art, {
      'plans': [HubArt.travelingCouple],
      'events': [ListingArt.ferrisWheel],
      'stays': [HubArt.camping, HubArt.childStay],
      'taxi': ['assets/images/design/hub/yellow_taxi.png'],
      'groups': [HubArt.buddies],
      'rentals': [HubArt.rentals],
      'adventures': [HubArt.adventure],
      'guide': [HubArt.trekking, HubArt.guide],
    });
    final size = {for (final t in HubTiles.all) t.id: t.art.first.size};
    expect(size['stays'], 165);
    expect(size['taxi'], 205);
    expect(size['events'], 165);
    for (final id in ['plans', 'groups', 'rentals', 'adventures', 'guide']) {
      expect(HubTiles.all.firstWhere((t) => t.id == id).art.every((a) => a.size == 190), isTrue, reason: id);
    }
    for (final t in HubTiles.all) {
      expect(t.textWidthFactor, lessThan(0.52));
      final a = t.art.first;
      if (t.side == HubTileSide.textLeft) {
        expect(a.right, isNotNull, reason: t.id);
      } else {
        expect(a.left, isNotNull, reason: t.id);
      }
    }
  });

  testWidgets('tile is 160 high and its art box is 158 wide', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: HubTile(config: HubTiles.all.first, onTap: () {}),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(HubTile)).height, closeTo(DS.s(160), 0.001));
    final art = tester.widgetList<Positioned>(find.byType(Positioned)).where((p) => p.width == DS.s(158));
    expect(art.length, 1);
    expect(art.first.top, DS.s(-46));
    expect(art.first.bottom, DS.s(2));
  });
}
