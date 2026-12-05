import 'package:bakhli/features/explore/home/destinations_store.dart';
import 'package:bakhli/features/explore/home/explore_destinations_screen.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/trip/widgets/trip_city_tile.dart';
import 'package:bakhli/features/trip/widgets/trip_popular_rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../social/shared/social_test_support.dart';
import 'explore_home_kit.dart';

const _busy = Destination(cityKey: 1, name: 'Manali', state: 'Himachal Pradesh', activePlans: 3);
const _quiet = Destination(cityKey: 2, name: 'Kasol', state: 'Himachal Pradesh', activePlans: 0);

Map<String, dynamic> _json(Destination d) => {'cityKey': d.cityKey, 'name': d.name, 'state': d.state, 'activePlans': d.activePlans};

void main() {
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.testMode = true;
    Get.reset();
  });
  tearDown(Get.reset);

  test('a count above 0 is kept; 0 leaves the name alone', () {
    final busy = DestinationsStore.tileOf(_busy);
    expect(busy.activePlans, 3);
    expect(busy.city.stateName, 'Himachal Pradesh');
    final quiet = DestinationsStore.tileOf(_quiet);
    expect(quiet.activePlans, isNull);
    expect(quiet.city.name, 'Kasol');
    expect(quiet.city.stateName, isEmpty);
    expect(quiet.city.cityKey, 2);
  });

  testWidgets('the rail draws every city: the count on one, only the name on the other, never "0 active plans"', (t) async {
    TripCityCatalog.to.seedForTest(const []);
    await pumpSocial(
      t,
      Scaffold(body: TripPopularRail(scenic: true, cities: [for (final d in const [_busy, _quiet]) DestinationsStore.tileOf(d)])),
    );
    expect(find.byType(TripCityTile), findsNWidgets(2));
    expect(find.text('3 active plans'), findsOneWidget);
    expect(find.text('Kasol'), findsOneWidget);
    expect(find.text('0 active plans'), findsNothing);
    expect(find.text('Himachal Pradesh'), findsNothing);
    await drain(t);
  });

  testWidgets('See all and its search show a 0 city by name only', (t) async {
    final kit = ExploreRepoKit();
    kit.transport.when('GET', OutingPaths.destinations, (_) => envelope({'items': [_json(_busy), _json(_quiet)], 'nextCursor': null}));
    TripCityCatalog.to.seedForTest(const [
      TripCityModel(cityKey: 2, name: 'Kasol', stateName: 'Himachal Pradesh', latitude: 32, longitude: 77.3, isPopularDestination: true),
    ]);
    await pumpSocial(t, ExploreDestinationsScreen(store: storeWith(kit)));
    expect(find.byType(TripCityTile), findsNWidgets(2));
    expect(find.text('3 active plans'), findsOneWidget);
    expect(find.text('0 active plans'), findsNothing);
    expect(find.text('Himachal Pradesh'), findsNothing);

    await t.enterText(find.byType(TextField), 'Kasol');
    await settle(t);
    expect(find.byType(TripCityTile), findsOneWidget);
    expect(find.text('0 active plans'), findsNothing);
    expect(find.text('Himachal Pradesh'), findsNothing);
    await drain(t);
  });
}
