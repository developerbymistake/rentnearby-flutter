import 'dart:convert';
import 'dart:io';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/explore/widgets/rail_chevron.dart';
import 'package:bakhli/features/outings/feed/feed_card.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/plan_limits/item_limit_gate.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/trip/widgets/trip_city_tile.dart';
import 'package:bakhli/features/trip/widgets/trip_popular_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../../../support/five_sizes.dart';

Map<String, dynamic> _x(String name) => jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync()) as Map<String, dynamic>;

class _Catalog extends TripCityCatalog {
  int loads = 0;

  @override
  void warmFromDisk() {}

  @override
  Future<List<TripCityModel>> load({bool force = false}) async {
    loads++;
    return popular();
  }

  @override
  List<TripCityModel> popular({String? stateName}) => [
        for (var i = 0; i < 3; i++)
          TripCityModel(cityKey: i, name: 'Popular city $i', stateName: 'Uttarakhand', latitude: 1, longitude: 1, isPopularDestination: true, spotCount: 4),
      ];
}

void main() {
  useBuddyRenderScale();

  tearDown(() {
    ItemLimitGate.debugReset();
    Get.reset();
  });

  group('RailChevron', () {
    testWidgets('round chevron, "See all <title>" for TalkBack, one tap', (t) async {
      var taps = 0;
      await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: RailChevron(title: 'Trending Plans', onTap: () => taps++)))));
      expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
      expect(find.text('See all'), findsNothing);
      expect(find.bySemanticsLabel('More Trending Plans'), findsOneWidget);
      await t.tap(find.byType(RailChevron));
      expect(taps, 1);
    });

    testWidgets('as a TitleRow3D trailing it replaces the text action', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: TitleRow3D(title: 'Upcoming Plans', action: 'See all', trailing: RailChevron(title: 'Upcoming Plans', onTap: () {}))),
      ));
      expect(find.byType(RailChevron), findsOneWidget);
      expect(find.text('See all'), findsNothing);
    });
  });

  group('FeedCard opt-in parameters', () {
    setUp(() => Get.put<TripCityCatalog>(TripCityCatalog()..seedForTest(const [])));
    tearDown(Get.reset);

    final outing = Outing.parse((_x('explore_home.json')['trending'] as List).first as Map<String, dynamic>);

    testWidgets('default: cover 104 and the width of the parent (old callers unchanged)', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [FeedCard(outing: outing, onTap: () {})]))));
      final cover = t.widget<SizedBox>(find.descendant(of: find.byType(FeedCardFrame), matching: find.byType(SizedBox)).first);
      expect(cover.height, DS.s(104));
      expect(t.getSize(find.byType(FeedCard)).width, t.getSize(find.byType(ListView)).width);
    });

    testWidgets('rail: fixed width and a taller cover; heightOf fits the laid-out card', (t) async {
      final w = DS.s(305);
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: FeedCard(outing: outing, onTap: () {}, coverHeight: DS.s(168), width: w),
          ),
        ),
      ));
      expect(t.getSize(find.byType(FeedCard)).width, w);
      final cover = t.widget<SizedBox>(find.descendant(of: find.byType(FeedCardFrame), matching: find.byType(SizedBox)).first);
      expect(cover.height, DS.s(168));
      final real = t.getSize(find.byType(FeedCardFrame)).height;
      final ctx = t.element(find.byType(FeedCard));
      final est = FeedCard.heightOf(ctx, outing, width: w, coverHeight: DS.s(168));
      expect(est, greaterThanOrEqualTo(real - 0.5));
      expect(est, lessThan(real + DS.s(40)));
    });
  });

  group('TripCityTile activePlans', () {
    const city = TripCityModel(cityKey: 9, name: 'Nainital', stateName: 'Uttarakhand', latitude: 0, longitude: 0, spotCount: 12);

    testWidgets('default hub card keeps the state line and the spot count', (t) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 180, child: TripCityTile(city: city, width: 180, hub: true, onTap: () {}))))));
      expect(find.text('Uttarakhand'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.textContaining('active plan'), findsNothing);
    });

    testWidgets('Explore: green dot line replaces the state and the count; the tap is the given one', (t) async {
      var taps = 0;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 180, child: TripCityTile(city: city, width: 180, hub: true, activePlans: 12, onTap: () => taps++)))),
      ));
      expect(find.text('12 active plans'), findsOneWidget);
      expect(find.text('Uttarakhand'), findsNothing);
      expect(find.text('12'), findsNothing);
      expect(find.byType(RoundGoButton), findsNothing);
      await t.tap(find.byType(TripCityTile));
      expect(taps, 1);
    });

    test('one plan reads singular', () {
      expect(TripCityTile.activePlansLabel(1), '1 active plan');
      expect(TripCityTile.activePlansLabel(31), '31 active plans');
    });
  });

  group('TripPopularRail', () {
    testWidgets('default: catalog cities, "See all" opens the create flow (Trips page unchanged)', (t) async {
      ItemLimitGate.limits = () => SeekerItemLimits.unknown;
      final cat = _Catalog();
      Get.put<TripCityCatalog>(cat, permanent: true);
      await t.pumpWidget(GetMaterialApp(
        home: const Scaffold(body: SingleChildScrollView(child: TripPopularRail())),
        getPages: [GetPage(name: OutingRouteNames.create, page: () => const Scaffold(body: Text('create-page')))],
      ));
      await t.pumpAndSettle();
      expect(cat.loads, 1);
      expect(find.text('Popular city 0'), findsOneWidget);
      expect(find.textContaining('active plan'), findsNothing);
      await t.tap(find.text('See all'));
      await t.pumpAndSettle();
      expect(find.text('create-page'), findsOneWidget);
    });

    testWidgets('Explore: given cities with counts, chevron, own tile tap, no catalog load', (t) async {
      final cat = _Catalog();
      Get.put<TripCityCatalog>(cat, permanent: true);
      final dest = Destination.listOf(_x('destinations.json'));
      final tapped = <int>[];
      var more = 0;
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: TripPopularRail(
              cities: [for (final d in dest) (city: d.toTileCity(), activePlans: d.activePlans)],
              onTileTap: (c) => tapped.add(c.cityKey),
              trailing: RailChevron(title: 'Popular Destinations', onTap: () => more++),
            ),
          ),
        ),
      ));
      await t.pumpAndSettle();
      expect(cat.loads, 0);
      expect(find.text('See all'), findsNothing);
      expect(find.text('12 active plans'), findsOneWidget);
      expect(find.text('3 active plans'), findsOneWidget);
      await t.tap(find.text('Nainital'));
      expect(tapped, [210000001]);
      await t.tap(find.byType(RailChevron));
      expect(more, 1);
    });

    testWidgets('Explore with no trailing: title only; an empty list keeps the heading with one line', (t) async {
      Get.put<TripCityCatalog>(_Catalog(), permanent: true);
      final dest = Destination.listOf(_x('destinations.json'));
      await t.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            TripPopularRail(cities: [for (final d in dest) (city: d.toTileCity(), activePlans: d.activePlans)], title: 'Popular Destinations'),
            const TripPopularRail(key: ValueKey('empty'), cities: []),
          ]),
        ),
      ));
      await t.pumpAndSettle();
      expect(find.text('Popular Destinations'), findsOneWidget);
      expect(find.byType(RailChevron), findsNothing);
      expect(find.text('See all'), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('empty')), matching: find.byType(TitleRow3D)), findsOneWidget);
      expect(find.descendant(of: find.byKey(const ValueKey('empty')), matching: find.text('No destinations yet')), findsOneWidget);
    });
  });

  testSevenSizes('Explore destination rail fits', () {
    Get.put<TripCityCatalog>(_Catalog(), permanent: true);
    final dest = Destination.listOf(_x('destinations.json'));
    return Scaffold(
      body: SingleChildScrollView(
        child: TripPopularRail(cities: [for (final d in dest) (city: d.toTileCity(), activePlans: d.activePlans)], trailing: RailChevron(title: 'Popular Destinations', onTap: () {})),
      ),
    );
  }, sizes: const [Size(320, 640), Size(392, 800), Size(800, 1280)]);
}
