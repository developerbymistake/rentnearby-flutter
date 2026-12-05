import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/taxi/guest/stay_taxis_section.dart';
import 'package:bakhli/features/taxi/guest/taxi_browse_repository.dart';
import 'package:bakhli/features/taxi/guest/taxi_card.dart';
import 'package:bakhli/features/taxi/models/taxi_browse_item.dart';
import 'package:bakhli/features/trip/travel_find.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../e2e_journeys/nearby/nearby_support.dart';
import '../outings/data/fake_outing_transport.dart';

class _Browse extends TaxiBrowseRepository {
  List<TaxiBrowseItem> items = const [];
  Object? error;
  final keys = <int?>[];

  @override
  Future<TaxiBrowsePage> browseLocal({
    required DateTime date,
    String? districtId,
    int? cityKey,
    String? cityId,
    String? category,
    bool cityOnly = false,
    bool localRate = false,
    int page = 1,
    int pageSize = 20,
    ({double lat, double lng})? centre,
  }) {
    keys.add(cityKey);
    final e = error;
    return e != null ? Future.error(e) : Future.value((items: items, hasMore: false));
  }
}

TaxiBrowseItem _taxi(String id) => TaxiBrowseItem(
      id: id,
      driverName: 'Driver $id',
      vehicleTypeName: 'Sedan',
      plateDisplay: '',
      routeCount: 1,
      matchReversed: false,
      createdAt: DateTime(2026),
    );

void main() {
  late FakeOutingTransport transport;
  late _Browse browse;
  late OutingRepository before;
  late List<(String, Map<String, dynamic>)> opened;

  setUp(() {
    Get.reset();
    Get.put<TabConfigController>(JTabs());
    transport = FakeOutingTransport();
    transport.when('POST', OutingPaths.nearestCity, (_) => envelope(sample('nearest_city.json')));
    before = OutingRepository.instance;
    OutingRepository.instance = OutingRepository(transport: transport, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'me'));
    browse = _Browse();
    opened = [];
    TravelFind.allowed = (_) => true;
    TravelFind.open = (route, args) async => opened.add((route, args));
  });

  tearDown(() {
    OutingRepository.instance = before;
    TravelFind.reset();
    Get.reset();
  });

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: StayTaxisSection(toLat: 29.38, toLng: 79.45, repo: browse))),
    ));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(seconds: 1));
    }
  }

  const heading = 'Local taxis in Nainital';

  testWidgets('heading names the stay catalog city and its local taxis follow', (t) async {
    browse.items = [_taxi('a'), _taxi('b')];
    await pump(t);
    expect(find.text(heading), findsOneWidget);
    expect(find.byType(TaxiCard), findsNWidgets(2));
    expect(browse.keys, [210000001]);
    expect(transport.calls.single.body, {'latitude': 29.38, 'longitude': 79.45});
    expect(t.takeException(), isNull);
  });

  testWidgets('no local taxis: only the heading with See all, which opens the new search from the stay city', (t) async {
    await pump(t);
    expect(find.text(heading), findsOneWidget);
    expect(find.byType(TaxiCard), findsNothing);
    expect(find.text('Search taxis'), findsNothing);
    await t.tap(find.text('See all ›'));
    await t.pump(const Duration(seconds: 1));
    expect(opened.single.$1, AppRoutes.taxiBrowse);
    expect(opened.single.$2, {'cityName': 'Nainital', 'lat': 29.38, 'lng': 79.45});
    expect(t.takeException(), isNull);
  });

  testWidgets('a failed list keeps the heading and retries without asking the city again', (t) async {
    browse.error = StateError('boom');
    await pump(t);
    expect(find.text(heading), findsOneWidget);
    expect(find.text("Couldn't load taxis"), findsOneWidget);

    browse
      ..error = null
      ..items = [_taxi('a')];
    await t.tap(find.text('Retry'));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    expect(find.byType(TaxiCard), findsOneWidget);
    expect(transport.calls.length, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('catalog unavailable keeps its line and no heading', (t) async {
    transport.when('POST', OutingPaths.nearestCity, (c) => throw refusal(c.path, 503, 'CityCatalogUnavailable'));
    await pump(t);
    expect(find.text('Cities are loading. Please try again in a moment.'), findsOneWidget);
    expect(find.text('See all ›'), findsNothing);
    expect(browse.keys, isEmpty);
  });

  testWidgets('offline keeps its line and no heading', (t) async {
    transport.when('POST', OutingPaths.nearestCity,
        (c) => throw DioException(requestOptions: RequestOptions(path: c.path), type: DioExceptionType.connectionError));
    await pump(t);
    expect(find.text('No signal. Try again when you are online.'), findsOneWidget);
    expect(find.text('See all ›'), findsNothing);
    expect(browse.keys, isEmpty);
  });

  testWidgets('a stay outside the catalog says there are no taxis here', (t) async {
    transport.when('POST', OutingPaths.nearestCity, (_) => envelope(sample('nearest_city_none.json')));
    await pump(t);
    expect(find.text('No taxis here yet. Try a nearby city, or check again soon.'), findsOneWidget);
    expect(find.text('See all ›'), findsNothing);
    expect(browse.keys, isEmpty);
  });
}
