import 'dart:async';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/features/explore/home/explore_home_body.dart';
import 'package:bakhli/features/explore/home/destinations_store.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/seeker_home/seeker_home_parts.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/seeker_home/seeker_home_bindings.dart';
import 'package:bakhli/features/trip/data/trip_city_catalog.dart';
import 'package:bakhli/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/owner_fakes.dart' show FakeAuth, FakeTabs, initTestStorage;
import '../../outings/data/fake_outing_transport.dart' show RecordedCall;
import 'explore_home_kit.dart';

var _mainBuilds = 0;

class _Main extends StatefulWidget {
  const _Main();

  @override
  State<_Main> createState() => _MainState();
}

class _MainState extends State<_Main> {
  @override
  void initState() {
    super.initState();
    _mainBuilds++;
    SeekerHomeBindings.ensure();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: HomeScreen());
}

class _Rig {
  final ExploreRepoKit kit = ExploreRepoKit();
  late final FakeAuth auth;

  Map<String, dynamic> answer([String? city]) {
    final j = exploreHomeJson();
    if (city != null) (j['destinations'] as List).first['name'] = city;
    return envelope(j);
  }

  Future<void> start(WidgetTester t) async {
    t.view.physicalSize = const Size(392, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Get.reset();
    _mainBuilds = 0;
    final previous = OutingRepository.instance;
    final previousCache = OutingCache.instance;
    OutingRepository.instance = kit.repo;
    OutingCache.instance = kit.repo.cache;
    addTearDown(() {
      ExploreHomeController.maybe?.onClose();
      OutingRepository.instance = previous;
      OutingCache.instance = previousCache;
      Get.reset();
    });
    kit.transport.when('GET', OutingPaths.explore, (_) => answer());
    Get.put<TabConfigController>(FakeTabs(), permanent: true);
    auth = Get.put<AuthController>(FakeAuth(), permanent: true) as FakeAuth;
    TripCityCatalog.to.seedForTest(const []);
  }

  void signIn(String id) {
    kit.user = id;
    auth.signIn(role: UserRoleKeys.seeker, id: id);
  }

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(GetMaterialApp(
      initialRoute: AppRoutes.main,
      navigatorObservers: [TopRouteObserver()],
      getPages: [
        GetPage(name: AppRoutes.main, page: () => const _Main()),
        GetPage(name: AppRoutes.login, page: () => const Scaffold(body: Text('login page'))),
        GetPage(name: '/not-listed', page: () => const Scaffold(body: Text('other page'))),
      ],
    ));
    await settle(t);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
      // The storage boxes write real files.
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    }
  }

  Future<void> logout(WidgetTester t) async {
    await t.runAsync(() => auth.forceLogout(reason: LogoutReason.explicitLogout));
    await settle(t);
    expect(find.text('login page'), findsOneWidget);
    expect(ExploreHomeController.maybe, isNull);
    expect(DestinationsStore.maybe, isNull);
    // ApiService joins logouts that start within 3 seconds of the last one.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 3100)));
    await t.pump(const Duration(seconds: 4));
  }

  Future<void> login(WidgetTester t, String id) async {
    signIn(id);
    unawaited(Get.offAllNamed(AppRoutes.main));
    await settle(t);
  }

  /// Drops the deadline timers of requests the test leaves unanswered.
  Future<void> close(WidgetTester t) async {
    Get.delete<ExploreHomeController>(force: true);
    await t.pump(const Duration(seconds: 5));
  }

  Iterable<RecordedCall> get asks => kit.transport.calls.where((c) => c.path == OutingPaths.explore);
}

void _expectHome(String? city) {
  expect(find.byKey(ExploreHomeBody.skeletonKey), findsNothing);
  expect(find.text('Popular Destinations'), findsOneWidget);
  expect(ExploreHomeController.maybe?.home.value, isNotNull);
  if (city != null) expect(ExploreHomeController.maybe!.home.value!.destinations.first.name, city);
}

void main() {
  setUpAll(() => initTestStorage('explore_relogin'));

  testWidgets('logout, other number: Home loads although the answer comes after the login page is gone', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-a');
    await rig.open(t);
    _expectHome(null);

    await rig.logout(t);
    final gate = Completer<void>();
    rig.kit.transport.gate = gate;
    await rig.login(t, 'user-b');
    await t.pump(const Duration(seconds: 1));
    gate.complete();
    await rig.settle(t);

    _expectHome(null);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('ten logout and login cycles keep loading Home, each user with the own answer', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-0');
    await rig.open(t);
    for (var i = 1; i <= 10; i++) {
      await rig.logout(t);
      rig.kit.transport.when('GET', OutingPaths.explore, (_) => rig.answer('City $i'));
      final gate = Completer<void>();
      rig.kit.transport.gate = gate;
      await rig.login(t, 'user-$i');
      expect(find.byKey(ExploreHomeBody.skeletonKey), findsOneWidget, reason: 'cycle $i shows no copy of another user');
      gate.complete();
      await rig.settle(t);
      _expectHome('City $i');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  testWidgets('a request that never ends becomes Retry at the deadline; Retry sends a new one; the old late answer still fills', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-a');
    final first = Completer<void>();
    rig.kit.transport.gate = first;
    await rig.open(t);
    expect(find.byKey(ExploreHomeBody.skeletonKey), findsOneWidget);
    await t.pump(ExploreHomeController.deadline);
    await t.pump();
    expect(find.byKey(ExploreHomeBody.skeletonKey), findsNothing);
    expect(find.byKey(ExploreHomeBody.errorKey), findsOneWidget);
    expect(rig.asks.length, 1);

    final second = Completer<void>();
    rig.kit.transport.gate = second;
    await t.tap(find.descendant(of: find.byType(SeekerRailsErrorCard), matching: find.text('Retry')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(rig.asks.length, 2);
    expect(find.byKey(ExploreHomeBody.skeletonKey), findsOneWidget);

    first.complete();
    await rig.settle(t);
    _expectHome(null);
    second.complete();
    await rig.settle(t);
    _expectHome(null);
  });

  testWidgets('an answer after the deadline replaces the Retry card', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-a');
    final gate = Completer<void>();
    rig.kit.transport.gate = gate;
    await rig.open(t);
    await t.pump(ExploreHomeController.deadline);
    await t.pump();
    expect(find.byKey(ExploreHomeBody.errorKey), findsOneWidget);
    gate.complete();
    await rig.settle(t);
    expect(find.byKey(ExploreHomeBody.errorKey), findsNothing);
    _expectHome(null);
  });

  testWidgets('pull to refresh ends at the deadline and keeps the shown Home', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-a');
    await rig.open(t);
    rig.kit.transport.gate = Completer<void>();
    var done = false;
    unawaited(ExploreHomeController.to.reload().then((_) => done = true));
    await t.pump(ExploreHomeController.deadline);
    await t.pump();
    expect(done, isTrue);
    _expectHome(null);
  });

  testWidgets('the saved copy shows before the answer, goes at logout and is never shown to another user', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.kit.transport.when('GET', OutingPaths.explore, (_) => rig.answer('Saved A'));
    rig.signIn('user-a');
    await rig.open(t);
    expect(await rig.kit.repo.cache.readSnapshot(ExploreHomeController.snapshotName), isNotNull);

    // A cold start of the same user: memory is empty, the disk copy stays.
    Get.delete<ExploreHomeController>(force: true);
    rig.kit.repo.cache.evictWhere((_) => true);
    rig.kit.transport.gate = Completer<void>();
    unawaited(Get.offAllNamed(AppRoutes.main));
    await rig.settle(t);
    _expectHome('Saved A');
    expect(find.byKey(ExploreHomeBody.skeletonKey), findsNothing);

    rig.kit.transport.gate = null;
    await rig.logout(t);
    rig.kit.user = 'user-a';
    expect(await rig.kit.repo.cache.readSnapshot(ExploreHomeController.snapshotName), isNull);

    rig.kit.transport.gate = Completer<void>();
    await rig.login(t, 'user-b');
    expect(find.byKey(ExploreHomeBody.skeletonKey), findsOneWidget);
    expect(ExploreHomeController.maybe!.home.value, isNull);
    await rig.close(t);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('another user copy left on the phone is not read', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-a');
    await rig.open(t);
    Get.delete<ExploreHomeController>(force: true);
    rig.kit.repo.cache.evictWhere((_) => true);
    rig.kit.transport.gate = Completer<void>();
    rig.signIn('user-b');
    unawaited(Get.offAllNamed(AppRoutes.main));
    await rig.settle(t);
    expect(ExploreHomeController.maybe!.home.value, isNull);
    expect(find.byKey(ExploreHomeBody.skeletonKey), findsOneWidget);
    await rig.close(t);
  });

  testWidgets('a late answer of the previous user is dropped', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-a');
    final gate = Completer<void>();
    rig.kit.transport.gate = gate;
    await rig.open(t);
    final old = ExploreHomeController.to;
    rig.kit.transport.gate = Completer<void>();
    rig.signIn('user-b');
    await t.pump();
    gate.complete();
    await t.pump(const Duration(milliseconds: 100));
    expect(old.home.value, isNull);
    expect(await rig.kit.repo.cache.readSnapshot(ExploreHomeController.snapshotName), isNull);
    await rig.close(t);
  });

  testWidgets('a notification tap on a page above main does not build main again', (t) async {
    final rig = _Rig();
    await rig.start(t);
    rig.signIn('user-a');
    await rig.open(t);
    final controller = ExploreHomeController.to;
    unawaited(Get.toNamed<void>('/not-listed'));
    await rig.settle(t);
    NotificationService().dispatchTapForTest({'notification_type': 'broadcast'});
    await rig.settle(t);
    expect(Get.currentRoute, AppRoutes.main);
    expect(_mainBuilds, 1);
    expect(identical(ExploreHomeController.maybe, controller), isTrue);
    expect(controller.isClosed, isFalse);
  });
}
