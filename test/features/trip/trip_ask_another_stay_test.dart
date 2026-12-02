import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/trip/trip_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  testWidgets('open_stay_opens_find_stay_for_the_outing_by_id', (t) async {
    final opened = <Map>[];
    await t.pumpWidget(GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const Scaffold(body: Text('home'))),
        GetPage(
          name: AppRoutes.tripStay,
          page: () {
            opened.add(Map.of(Get.arguments as Map));
            return const Scaffold(body: Text('stay list'));
          },
        ),
      ],
    ));
    TripNavigation.openStay('t1', nearLat: 29.3, nearLng: 79.5);
    await t.pumpAndSettle();
    expect(opened.single['tripId'], 't1');
    expect(opened.single['nearLat'], 29.3);
    expect(opened.single.containsKey('legIndex'), isFalse, reason: 'one city, no legs (07 D17)');
  });

  test('ask another stay from replies opens Find stay of the same outing', () {
    final src = File('lib/features/trip/screens/trip_replies_screen.dart').readAsStringSync();
    expect(src, contains('TripNavigation.openStay('));
    expect(src, isNot(contains('legIndex')));
  });
}
