import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/features/nearby/controllers/nearby_centre_controller.dart';
import 'package:bakhli/features/nearby/models/nearby_models.dart';
import 'package:bakhli/features/stay/guest/v2/stay_feed_item.dart';
import 'package:bakhli/features/stay/guest/v2/stay_feed_repository.dart';
import 'package:bakhli/features/stay/guest/v2/stay_landing_controller_v2.dart';
import 'package:bakhli/features/stay/guest/v2/stay_landing_screen_v2.dart';
import 'package:bakhli/features/stay/stay_types_controller.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_list_screen_v2.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_search_card.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_seeker_cache.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/models/place_result_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../../e2e_journeys/nearby/nearby_support.dart';
import '../../nearby_taxi/fake_taxi_feed_repo.dart';
import '../../support/real_phone.dart';

const _home = LatLng(29.2, 79.5);
const _args = {'cityName': 'Manali', 'lat': 32.24, 'lng': 77.19};

class _StayRepo extends StayFeedRepository {
  final centres = <LatLng>[];

  @override
  Future<NearbyPage<StayFeedItem>> fetch({required LatLng centre, String? stayTypeId, String? meals, String? token}) async {
    centres.add(centre);
    return const NearbyPage();
  }
}

class _Types extends StayTypesController {
  @override
  void ensureLoaded() {}
}

void main() {
  late _StayRepo stays;
  late FakeRepo taxis;
  PlaceResult? picked;

  setUp(() {
    Get.reset();
    TaxiSeekerCache.clearMemory();
    (Get.put<LocationController>(JLoc()) as JLoc).userLocation.value = _home;
    Get.put<AuthController>(JAuth());
    Get.put<TabConfigController>(JTabs());
    Get.put<StayTypesController>(_Types());
    Get.put(NearbyCentreController());
    stays = _StayRepo();
    taxis = FakeRepo();
    picked = null;
  });

  tearDown(Get.reset);

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> start(WidgetTester t, {Size size = phoneSize, double scale = 1}) => pumpPhone(
        t,
        const SizedBox(),
        size: size,
        textScale: scale,
        pages: [
          GetPage(name: AppRoutes.stayBrowse, page: () => StayLandingScreenV2(root: false, repo: stays, pickPlace: (_, _) async => picked)),
          GetPage(name: AppRoutes.taxiBrowse, page: () => TaxiListScreenV2(root: false, repo: taxis)),
        ],
      );

  testWidgets('stays: the trip city is listed, the app centre is untouched, and the next visit is the usual one', (t) async {
    await start(t);
    Get.toNamed(AppRoutes.stayBrowse, arguments: _args);
    await settle(t);
    expect(stays.centres.last, const LatLng(32.24, 77.19));
    expect(find.text('Stays near Manali'), findsWidgets);
    expect(find.text('Map view'), findsNothing);
    expect(NearbyCentreController.to.hasPin, isFalse);
    expect(Get.isRegistered<StayLandingControllerV2>(tag: StayLandingControllerV2.tag), isFalse);

    Get.back();
    await settle(t);
    Get.toNamed(AppRoutes.stayBrowse);
    await settle(t);
    expect(stays.centres.last, _home);
    expect(find.text('Stays near you'), findsOneWidget);
    expect(find.text('Map view'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('stays: a place picked in the search bar leaves the trip city', (t) async {
    picked = PlaceResult(name: 'Kasol', subtitle: '', latLng: const LatLng(32.01, 77.31));
    await start(t);
    Get.toNamed(AppRoutes.stayBrowse, arguments: _args);
    await settle(t);
    await t.tap(find.text('Manali'));
    await settle(t);
    expect(stays.centres.last, const LatLng(32.01, 77.31));
    expect(find.text('Stays near Kasol'), findsOneWidget);
    expect(find.text('Map view'), findsOneWidget);
  });

  testWidgets('taxis: the trip city is listed, nothing is pinned or saved, and the next visit is the usual one', (t) async {
    await start(t);
    Get.toNamed(AppRoutes.taxiBrowse, arguments: _args);
    await settle(t);
    expect(taxis.localCalls.last.lat, 32.24);
    expect(find.text('Taxis near Manali'), findsWidgets);
    expect(NearbyCentreController.to.hasPin, isFalse);

    Get.back();
    await settle(t);
    Get.toNamed(AppRoutes.taxiBrowse);
    await settle(t);
    expect(taxis.localCalls.last.lat, _home.latitude);
    expect(find.text('Taxis near Manali'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('taxis: a preset city wins over the GPS city and the Stays pin; To is empty and the date is today', (t) async {
    const gps = LatLng(29.22, 79.51);
    final haldwani = CityModel(id: 'hld', districtId: 'd1', name: 'Haldwani', latitude: 29.22, longitude: 79.51);
    final loc = Get.find<LocationController>();
    loc.userLocation.value = gps;
    loc.gpsCity.value = haldwani;
    loc.autoCity.value = haldwani;
    NearbyCentreController.to.setPin(const LatLng(32.01, 77.31), 'Kasol');
    loc.searchPinOverride.value = const LatLng(32.01, 77.31);
    loc.searchPinLabel.value = 'Kasol';
    await start(t);
    Get.toNamed(AppRoutes.taxiBrowse, arguments: _args);
    await settle(t);
    final card = t.widget<TaxiSearchCard>(find.byType(TaxiSearchCard));
    expect(card.fromLabel, 'Manali');
    expect(card.toLabel, isNull);
    expect(card.isToday, isTrue);
    expect(taxis.localCalls, isNotEmpty);
    expect(taxis.localCalls.map((c) => c.lat), everyElement(32.24));
    expect(find.text('Taxis near Manali'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('trip city lists fit 320 dp with large text', (t) async {
    await start(t, size: const Size(320, 568), scale: 1.3);
    Get.toNamed(AppRoutes.stayBrowse, arguments: _args);
    await settle(t);
    expect(t.takeException(), isNull);
    Get.back();
    await settle(t);
    Get.toNamed(AppRoutes.taxiBrowse, arguments: _args);
    await settle(t);
    expect(t.takeException(), isNull);
  });
}
