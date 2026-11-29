import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile_config.dart';
import 'package:flutter/material.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hub shows the eight mock tiles in order; where, stays, taxi, groups and buddy are live', () {
    final v = HubTiles.visible();
    expect(v.map((t) => t.id).toList(), ['where', 'stays', 'taxi', 'groups', 'buddy', 'rentals', 'adventures', 'guide']);
    expect(v.where((t) => t.status == HubTileStatus.live).map((t) => t.id).toList(), ['where', 'stays', 'taxi', 'groups', 'buddy']);
    expect(v.where((t) => t.status == HubTileStatus.soon).map((t) => t.id).toList(), ['rentals', 'adventures', 'guide']);
    expect(v.firstWhere((t) => t.id == 'stays').route, AppRoutes.stayBrowse);
    expect(v.firstWhere((t) => t.id == 'taxi').route, AppRoutes.taxiBrowse);
    expect(v.firstWhere((t) => t.id == 'groups').route, AppRoutes.travelBuddies);
    expect(v.firstWhere((t) => t.id == 'buddy').route, AppRoutes.people);
  });

  test('stays, taxi and rent a bike tiles carry the mock copy', () {
    HubTileConfig tile(String id) => HubTiles.all.firstWhere((t) => t.id == id);
    expect(tile('stays').line, 'Homestays, villas and more');
    expect(tile('stays').title, 'STAYS');
    expect(tile('taxi').line, 'Local taxis for your trip');
    expect(tile('taxi').title, 'TAXI');
    expect(tile('rentals').line, 'Bikes and scooters');
    expect(tile('rentals').title, 'RENT A BIKE');
  });

  test('tile sides alternate left and right', () {
    expect([for (final t in HubTiles.all) t.side], [
      for (var i = 0; i < HubTiles.all.length; i++) i.isEven ? HubTileSide.textLeft : HubTileSide.textRight,
    ]);
  });

  test('groups and buddy tiles carry their copy', () {
    final groups = HubTiles.all.firstWhere((t) => t.id == 'groups');
    expect(groups.line, 'Join destination and activity');
    expect(groups.title, 'TRAVEL GROUPS');
    final buddy = HubTiles.all.firstWhere((t) => t.id == 'buddy');
    expect(buddy.line, 'Find your perfect');
    expect(buddy.title, 'TRAVEL BUDDY');
  });

  test('groups tile has its own art, not the buddy art', () {
    final groups = HubTiles.all.firstWhere((t) => t.id == 'groups');
    final buddy = HubTiles.all.firstWhere((t) => t.id == 'buddy');
    final groupsArt = groups.art.map((a) => a.asset).toList();
    expect(groupsArt, [HubArt.buddies]);
    expect(groupsArt.any(buddy.art.map((a) => a.asset).contains), isFalse);
  });

  test('each tile shows its mock picture', () {
    final art = {for (final t in HubTiles.all) t.id: t.art.map((a) => a.asset).toList()};
    expect(art, {
      'where': [HubArt.travelingCouple],
      'stays': [HubArt.camping, HubArt.childStay],
      'taxi': ['assets/images/design/hub/yellow_taxi.png'],
      'groups': [HubArt.buddies],
      'buddy': [HubArt.finder],
      'rentals': [HubArt.rentals],
      'adventures': [HubArt.adventure],
      'guide': [HubArt.trekking, HubArt.guide],
    });
    final size = {for (final t in HubTiles.all) t.id: t.art.first.size};
    expect(size['stays'], 165);
    expect(size['taxi'], 205);
    for (final id in ['where', 'groups', 'buddy', 'rentals', 'adventures', 'guide']) {
      expect(HubTiles.all.firstWhere((t) => t.id == id).art.every((a) => a.size == 190), isTrue, reason: id);
    }
    for (final t in HubTiles.all) {
      expect(t.textWidthFactor, lessThan(0.52));
      final a = t.art.first;
      if (t.side == HubTileSide.textLeft) {
        expect(a.right, t.id == 'taxi' ? -14 : -8, reason: t.id);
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
