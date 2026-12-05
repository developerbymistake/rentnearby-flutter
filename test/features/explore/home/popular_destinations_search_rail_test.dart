import 'package:bakhli/features/explore/search/explore_search_screen.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../social/shared/social_test_support.dart';
import 'explore_home_kit.dart';

void main() {
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.testMode = true;
    Get.reset();
  });
  tearDown(Get.reset);

  testWidgets('the Explore search rail shows a 0 city by name only', (t) async {
    final kit = ExploreRepoKit();
    kit.transport.when(
      'GET',
      OutingPaths.destinations,
      (_) => envelope({
        'items': [
          {'cityKey': 1, 'name': 'Manali', 'state': 'Himachal Pradesh', 'activePlans': 3},
          {'cityKey': 2, 'name': 'Kasol', 'state': 'Himachal Pradesh', 'activePlans': 0},
        ],
        'nextCursor': null,
      }),
    );
    TripCityCatalog.to.seedForTest(const []);
    await pumpSocial(t, ExploreSearchScreen(store: storeWith(kit)));
    expect(find.text('Kasol'), findsWidgets);
    expect(find.text('3 active plans'), findsWidgets);
    expect(find.text('0 active plans'), findsNothing);
    expect(find.text('Himachal Pradesh'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await drain(t);
  });
}
