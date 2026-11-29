import 'dart:async';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/home_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/features/stay/guest/stay_navigation.dart';
import 'package:bakhli/features/stay/guest/v2/stay_landing_controller_v2.dart';
import 'package:bakhli/navigation/seeker_places.dart';
import 'package:bakhli/navigation/tab_keys.dart';
import 'package:bakhli/features/trip/controllers/my_trips_controller.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/features/trip/models/trip_city_model.dart';
import 'package:bakhli/features/trip/screens/trips_discovery_screen.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile.dart';
import 'package:bakhli/features/trip/widgets/hub/hub_tile_config.dart';
import 'package:bakhli/config/app_map_state.dart';
import 'package:bakhli/services/map_pause_observer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/owner_fakes.dart';

class _Catalog extends TripCityCatalog {
  @override
  void warmFromDisk() {}
  @override
  bool get hasData => true;
  @override
  Future<List<TripCityModel>> load({bool force = false}) async => const [];
}

class _Trips extends MyTripsController {
  @override
  Future<void> ensureLoaded() async {}
  @override
  Future<void> load({bool refresh = false}) async {}
}

class _Counted extends StatefulWidget {
  final VoidCallback onInit;
  final VoidCallback onDispose;
  const _Counted({required this.onInit, required this.onDispose});
  @override
  State<_Counted> createState() => _CountedState();
}

class _CountedState extends State<_Counted> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('stays page'));
}

class _Pushes extends NavigatorObserver {
  final names = <String?>[];
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => names.add(route.settings.name);
}

late FakeTabs _tabs;
late FakeAuth _auth;

Future<void> _pump(WidgetTester t) async {
  Get.put<TripCityCatalog>(_Catalog(), permanent: true);
  Get.put<MyTripsController>(_Trips(), permanent: true);
  t.view.physicalSize = const Size(412 * 3, 2400 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(GetMaterialApp(
    initialRoute: AppRoutes.main,
    getPages: [
      GetPage(name: AppRoutes.main, page: () => const TripsDiscoveryScreen()),
      GetPage(name: AppRoutes.stayBrowse, page: () => const Scaffold(body: Text('stays page'))),
      GetPage(name: AppRoutes.taxiBrowse, page: () => const Scaffold(body: Text('taxi page'))),
    ],
  ));
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

List<String> _shownIds(WidgetTester t) => [
      for (final w in t.widgetList<HubTile>(find.byType(HubTile, skipOffstage: false))) w.config.id,
    ];

void main() {
  setUpAll(() => initTestStorage('trips_one_page_test'));

  setUp(() {
    Get.testMode = true;
    _tabs = FakeTabs();
    Get.put<TabConfigController>(_tabs);
    _auth = FakeAuth();
    Get.put<AuthController>(_auth);
    _auth.signIn(role: UserRoleKeys.seeker);
    _auth.tabIndex.value = AppTabs.trips;
  });
  tearDown(Get.reset);

  testWidgets('Trips page shows the eight tiles in mock order', (t) async {
    await _pump(t);
    expect(_shownIds(t), ['where', 'stays', 'taxi', 'groups', 'buddy', 'rentals', 'adventures', 'guide']);
    expect(find.text('What do you need?'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the Stays tile pushes the stays page with a back stack', (t) async {
    await _pump(t);
    await t.tap(find.byKey(const ValueKey('hub-tile-stays')));
    await t.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.stayBrowse);
    expect(find.text('stays page'), findsOneWidget);
    expect(_auth.tabIndex.value, AppTabs.trips);
    Get.back();
    await t.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.main);
  });

  testWidgets('the Taxi tile pushes the taxi page', (t) async {
    await _pump(t);
    await t.tap(find.byKey(const ValueKey('hub-tile-taxi')));
    await t.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.taxiBrowse);
    expect(find.text('taxi page'), findsOneWidget);
    expect(_auth.tabIndex.value, AppTabs.trips);
  });

  testWidgets('admin turning STAYS or TAXI off hides that tile live', (t) async {
    await _pump(t);
    _tabs.setOff({AppTabKeys.stays});
    await t.pump();
    expect(_shownIds(t), isNot(contains('stays')));
    expect(_shownIds(t), contains('taxi'));
    _tabs.setOff({AppTabKeys.taxi});
    await t.pump();
    expect(_shownIds(t), contains('stays'));
    expect(_shownIds(t), isNot(contains('taxi')));
    _tabs.setOff({});
    await t.pump();
    expect(_shownIds(t), hasLength(8));
  });

  test('visible() without tab config keeps every tile', () {
    Get.reset();
    expect(HubTiles.visible().map((t) => t.id), contains('stays'));
    expect(HubTiles.visible().map((t) => t.id), contains('taxi'));
  });

  test('pushed stays controller is always active, the tab copy follows the tab', () {
    expect(StayLandingControllerV2(root: false).tabIndex, isNull);
    expect(StayLandingControllerV2(root: false).tabActive, isTrue);
    expect(StayLandingControllerV2().tabIndex, AppTabs.stays);
  });

  test('pushing the stay map clears a stale map pause', () {
    final o = MapPauseObserver();
    mapShouldPause.value = true;
    o.didPush(MaterialPageRoute<void>(builder: (_) => const SizedBox(), settings: const RouteSettings(name: '/stay-map')), null);
    expect(mapShouldPause.value, isFalse);
    o.didPush(MaterialPageRoute<void>(builder: (_) => const SizedBox(), settings: const RouteSettings(name: AppRoutes.taxiBrowse)), null);
    expect(mapShouldPause.value, isTrue);
    mapShouldPause.value = false;
  });

  test('the pushed stays page pauses the shell maps, its own map un-pauses and pauses again on pop', () {
    final o = MapPauseObserver();
    Route<void> r(String name) => MaterialPageRoute<void>(builder: (_) => const SizedBox(), settings: RouteSettings(name: name));
    final main = r(AppRoutes.main);
    final browse = r(AppRoutes.stayBrowse);
    final map = r(StayNavigation.mapRouteName);
    mapShouldPause.value = false;
    o.didPush(browse, main);
    expect(mapShouldPause.value, isTrue);
    o.didPush(map, browse);
    expect(mapShouldPause.value, isFalse);
    o.didPop(map, browse);
    expect(mapShouldPause.value, isTrue);
    o.didPop(browse, main);
    expect(mapShouldPause.value, isFalse);
  });

  testWidgets('opening Stays again reuses the stays page already in the stack', (t) async {
    Get.lazyPut<HomeController>(() => throw StateError('not built'));
    var built = 0;
    var disposed = 0;
    await t.pumpWidget(GetMaterialApp(
      initialRoute: AppRoutes.main,
      getPages: [
        GetPage(name: AppRoutes.main, page: () => const Scaffold(body: Text('main'))),
        GetPage(name: AppRoutes.stayBrowse, page: () => _Counted(onInit: () => built++, onDispose: () => disposed++)),
        GetPage(name: AppRoutes.stayDetail, page: () => const Scaffold(body: Text('detail'))),
      ],
    ));
    await t.pump();
    SeekerPlaces.openStays();
    await t.pumpAndSettle();
    Get.toNamed(AppRoutes.stayDetail);
    await t.pumpAndSettle();
    SeekerPlaces.openStays();
    await t.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.stayBrowse);
    expect(built, 1);
    expect(disposed, 0);
    Get.back();
    await t.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.main);
    expect(disposed, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('admin turning STAYS off closes the pushed stays map', (t) async {
    await t.pumpWidget(GetMaterialApp(
      initialRoute: AppRoutes.main,
      getPages: [
        GetPage(name: AppRoutes.main, page: () => const Scaffold(body: Text('main'))),
        GetPage(name: AppRoutes.stayBrowse, page: () => const Scaffold(body: Text('stays page'))),
      ],
    ));
    await t.pump();
    Get.toNamed(AppRoutes.stayBrowse);
    await t.pumpAndSettle();
    unawaited(Get.key.currentState!.push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: StayNavigation.mapRouteName),
      builder: (_) => const Scaffold(body: Text('map')),
    )));
    await t.pumpAndSettle();
    expect(Get.currentRoute, StayNavigation.mapRouteName);
    expect(SeekerPlaces.closesOnTabChange(_auth, Get.currentRoute), isFalse);
    _tabs.setOff({AppTabKeys.taxi});
    expect(SeekerPlaces.closesOnTabChange(_auth, Get.currentRoute), isFalse);
    _tabs.setOff({AppTabKeys.stays});
    expect(SeekerPlaces.closesOnTabChange(_auth, Get.currentRoute), isTrue);
    Get.until((r) => r.settings.name == AppRoutes.main);
    await t.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.main);
    expect(SeekerPlaces.closesOnTabChange(_auth, AppRoutes.stayBrowse), isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a shared stay link pushes the stays page, then the map on the global navigator', (t) async {
    final pushes = _Pushes();
    await t.pumpWidget(GetMaterialApp(
      initialRoute: AppRoutes.main,
      navigatorObservers: [pushes],
      getPages: [
        GetPage(name: AppRoutes.main, page: () => const Scaffold(body: Text('main'))),
        GetPage(name: AppRoutes.stayBrowse, page: () => const Scaffold(body: Text('stays page'))),
      ],
    ));
    await t.pump();
    pushes.names.clear();
    _auth.openPlace(AppPlace.stays, detail: true);
    StayNavigation.openMap();
    expect(pushes.names, [AppRoutes.stayBrowse, StayNavigation.mapRouteName]);
    expect(Get.currentRoute, StayNavigation.mapRouteName);
    expect(tabKeys[AppTabs.stays].currentState, isNull);
    expect(SeekerPlaces.hubActive, isTrue);
    await t.pumpWidget(const SizedBox());
  });
}
