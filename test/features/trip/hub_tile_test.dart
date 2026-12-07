import 'dart:math' as math;

import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_art.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/real_phone.dart';

void main() {
  test('hub order: CREATE TRIP, CREATE EVENT, CREATE BIKE RIDE, JOIN A TRIP, TAXI, STAYS, then the coming soon tiles', () {
    final v = HubTiles.visible();
    expect(v.map((t) => t.id).toList(), ['plans', 'events', 'rides', 'groups', 'taxi', 'stays', 'rentals', 'adventures', 'guide']);
    expect(v.where((t) => t.status == HubTileStatus.live).map((t) => t.id).toList(), ['plans', 'events', 'rides', 'groups', 'taxi', 'stays']);
    expect(v.firstWhere((t) => t.id == 'plans').route, OutingRouteNames.plansHub);
    expect(v.firstWhere((t) => t.id == 'events').route, OutingRouteNames.eventsHub);
    expect(v.firstWhere((t) => t.id == 'rides').route, OutingRouteNames.ridesHub);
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
    expect(tile('rides').line, 'Plan your next ride with a squad');
    expect(tile('rides').title, 'CREATE BIKE RIDE');
    expect(tile('rides').c1, ListingPalette.coral.tint);
    expect(tile('rides').c2, ListingPalette.coral.line);
    expect(tile('rides').text, ListingPalette.coral.text);
  });

  test('tile sides: the bike ride tile is third with its text left; every later tile flipped, so all nine alternate', () {
    expect({for (final t in HubTiles.all) t.id: t.side}, {
      'plans': HubTileSide.textLeft,
      'events': HubTileSide.textRight,
      'rides': HubTileSide.textLeft,
      'groups': HubTileSide.textRight,
      'taxi': HubTileSide.textLeft,
      'stays': HubTileSide.textRight,
      'rentals': HubTileSide.textLeft,
      'adventures': HubTileSide.textRight,
      'guide': HubTileSide.textLeft,
    });
    final first = HubTiles.all.map((t) => t.side).toList();
    for (var i = 1; i < first.length; i++) {
      expect(first[i], isNot(first[i - 1]), reason: 'tile $i');
    }
  });

  test('mirrored art keeps its mock offsets and is not cut', () {
    HubTileConfig tile(String id) => HubTiles.all.firstWhere((t) => t.id == id);
    expect(tile('groups').art.single.left, -12);
    expect(tile('taxi').art.single.right, -14);
    expect(tile('adventures').art.single.left, -8);
    expect(tile('rides').art.single.right, -8);
    expect([for (final a in tile('stays').art) (a.left, a.right)], [(64, null), (-42, null)]);
    expect([for (final a in tile('guide').art) (a.left, a.right)], [(null, -49), (null, 52)]);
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
      'rides': [HubArt.motorcycle],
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

  for (final width in const [320.0, 411.0]) {
    testWidgets('stays, adventures and bike ride art keep clear of the text at $width', (tester) async {
      DS.applyApproved();
      addTearDown(DS.debugReset);
      await loadRealFonts();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      // Clear margin of the drawn pixels inside each square picture on the side that faces the text.
      const leftInset = {HubArt.camping: 9 / 256, HubArt.childStay: 71 / 256, HubArt.adventure: 25 / 256, HubArt.motorcycle: 17 / 256};
      const rightInset = {HubArt.camping: 5 / 256, HubArt.childStay: 43 / 256, HubArt.adventure: 49 / 256};
      for (final id in ['stays', 'adventures', 'rides']) {
        final config = HubTiles.all.firstWhere((t) => t.id == id);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.theme,
            home: Scaffold(body: ListView(children: [Padding(padding: EdgeInsets.symmetric(horizontal: DS.s(16)), child: HubTile(config: config, onTap: () {}))])),
          ),
        );
        var textRight = 0.0;
        var textLeft = double.infinity;
        for (final text in [config.line, config.title]) {
          final p = tester.renderObject<RenderParagraph>(find.text(text));
          for (final b in p.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: text.length))) {
            textRight = math.max(textRight, p.localToGlobal(Offset(b.right, b.top)).dx);
            textLeft = math.min(textLeft, p.localToGlobal(Offset(b.left, b.top)).dx);
          }
        }
        for (final a in config.art) {
          final r = tester.getRect(find.byWidgetPredicate((w) => w is Art3D && w.asset == a.asset));
          if (config.side == HubTileSide.textLeft) {
            expect(r.left + r.width * leftInset[a.asset]!, greaterThan(textRight), reason: '$id ${a.asset}');
          } else {
            expect(r.right - r.width * rightInset[a.asset]!, lessThan(textLeft), reason: '$id ${a.asset}');
          }
        }
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final width in const [320.0, 360.0]) {
    testWidgets('with large text no word splits and no line is cut at $width', (tester) async {
      DS.applyApproved();
      addTearDown(DS.debugReset);
      await loadRealFonts();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      addTearDown(tester.view.reset);
      for (final config in HubTiles.all) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.theme,
            builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!),
            home: Scaffold(body: ListView(children: [Padding(padding: EdgeInsets.symmetric(horizontal: DS.s(16)), child: HubTile(config: config, onTap: () {}))])),
          ),
        );
        for (final text in [config.line, config.title]) {
          final p = tester.renderObject<RenderParagraph>(find.text(text));
          expect(p.didExceedMaxLines, isFalse, reason: '${config.id}: $text');
          for (final word in RegExp(r'\S+').allMatches(text)) {
            final boxes = p.getBoxesForSelection(TextSelection(baseOffset: word.start, extentOffset: word.end));
            expect(boxes.map((b) => b.top.round()).toSet(), hasLength(1), reason: '${config.id}: ${word[0]}');
          }
        }
        // The painted shape spans about 27..138 of the 160 high tile on the text side (shape 22..114 of 132).
        final tile = tester.getRect(find.byType(HubTile));
        final title = tester.getRect(find.text(config.title));
        final line = tester.getRect(find.text(config.line));
        expect(title.bottom, lessThanOrEqualTo(tile.top + DS.s(138)), reason: '${config.id}: the title leaves the tile shape');
        expect(line.top, greaterThanOrEqualTo(tile.top + DS.s(20)), reason: '${config.id}: the line leaves the tile shape');
        expect(tester.takeException(), isNull);
      }
    });
  }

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
