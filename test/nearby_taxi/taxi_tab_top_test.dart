import 'dart:io';
import 'dart:ui' as ui;

import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/features/nearby/controllers/nearby_centre_controller.dart';
import 'package:bakhli/features/nearby/models/nearby_models.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_feed_repository.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_popular_routes.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_search_card.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_list_controller_v2.dart';
import 'package:bakhli/features/taxi/guest/v2/taxi_list_screen_v2.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/models/place_result_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../e2e_journeys/nearby/nearby_support.dart';
import '../ui_golden/golden_support.dart';

class _Repo extends TaxiFeedRepository {
  @override
  Future<List<TaxiPopularRoute>> popularRoutes() async => const [];

  @override
  Future<NearbyPage<TaxiFeedItem>> local({required double lat, required double lng, String? pageToken, int pageSize = 20, String? category, String? date}) async =>
      NearbyPage(items: [
        TaxiFeedItem.fromJson({
          'id': 'a',
          'driverName': 'Ramesh Kumar',
          'vehicleTypeName': 'Innova',
          'plateDisplay': 'UK04',
          'routeCount': 2,
          'createdAt': '2026-11-01T00:00:00Z',
          'cityName': 'Haldwani',
          'stateName': 'Uttarakhand',
          'distanceKm': 5.0,
          'labelKey': 'near',
          'minFare': 900,
          'seats': 7,
          'localDayRate': 2500,
          'localDayKm': 80,
        })
      ]);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadGoldenFonts();
  });
  tearDown(Get.reset);

  for (final w in [300.0, 360.0]) {
    testWidgets('taxi tab has the search card (From, To, Date) and Search taxis at $w dp', (t) async {
      Get.reset();
      final loc = Get.put<LocationController>(JLoc()) as JLoc;
      loc.userLocation.value = const LatLng(29.2, 79.5);
      loc.autoCity.value = CityModel(id: 'hld', districtId: 'd', name: 'Haldwani', latitude: 29.21, longitude: 79.51);
      Get.put<AuthController>(JAuth());
      Get.put<TabConfigController>(JTabs());
      Get.put(NearbyCentreController());
      Get.put(TaxiListControllerV2(root: false, repo: _Repo()), tag: TaxiListControllerV2.tag);
      await pumpJourney(t, const TaxiListScreenV2(root: false), width: w, scale: 1.3, height: 760);
      expect(find.text('From'), findsOneWidget);
      expect(find.text('To *'), findsOneWidget);
      expect(find.textContaining('Showing near'), findsNothing);
      expect(find.text('Search any place'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.bySemanticsLabel('From, Haldwani'), findsOneWidget);
      expect(find.bySemanticsLabel('From, Near you'), findsNothing);
      expect(find.text('Taxis near Haldwani'), findsOneWidget);
      expect(find.bySemanticsLabel('To, Search a place'), findsOneWidget);
      expect(find.text('Date of journey'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Search taxis'), findsOneWidget);
      expect(t.widget<GradientPillButton>(find.descendant(of: find.byType(SearchTaxisButton), matching: find.byType(GradientPillButton))).onTap, isNotNull);
      expect(find.text('Ask'), findsNothing);
      expect(find.text('Ramesh Kumar'), findsOneWidget);
      expect(find.text('Call'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Enquiry'), findsNothing);
      expect(t.takeException(), isNull);
      final ro = t.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
      await t.runAsync(() async {
        final img = await ro.toImage(pixelRatio: 1);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        await Directory('F:/Dhasu/UI_Template_resume/Repair/shots').create(recursive: true);
        await File('F:/Dhasu/UI_Template_resume/Repair/shots/taxi_tab_top_${w.toInt()}.png').writeAsBytes(bytes!.buffer.asUint8List());
      });
    });
  }

  testWidgets('Search taxis with To empty shows the field error under To; picking a place clears it', (t) async {
    Get.reset();
    final loc = Get.put<LocationController>(JLoc()) as JLoc;
    loc.userLocation.value = const LatLng(29.2, 79.5);
    loc.autoCity.value = CityModel(id: 'hld', districtId: 'd', name: 'Haldwani', latitude: 29.21, longitude: 79.51);
    Get.put<AuthController>(JAuth());
    Get.put<TabConfigController>(JTabs());
    Get.put(NearbyCentreController());
    final c = Get.put(TaxiListControllerV2(root: false, repo: _Repo()), tag: TaxiListControllerV2.tag);
    await pumpJourney(t, const TaxiListScreenV2(root: false), width: 360, scale: 1.0, height: 760);
    expect(find.text('Choose where you are going'), findsNothing);
    await t.tap(find.text('Search taxis'));
    await t.pump(const Duration(milliseconds: 300));
    final err = find.text('Choose where you are going');
    expect(err, findsOneWidget);
    expect(t.widget<Text>(err).style?.fontSize, FieldMessage.errorStyle.fontSize);
    expect(t.widget<Text>(err).style?.color, Form3D.errorText);
    expect(t.getTopLeft(err).dy, greaterThan(t.getBottomLeft(find.text('Search a place')).dy - 0.5));
    expect(t.getBottomLeft(err).dy, lessThan(t.getTopLeft(find.text('Date of journey')).dy));
    c.setTo(PlaceResult(name: 'Nainital', subtitle: '', latLng: const LatLng(29.39, 79.45)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Choose where you are going'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
