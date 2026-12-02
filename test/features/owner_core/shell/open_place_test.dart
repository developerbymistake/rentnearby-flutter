import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/navigation/traveller_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:toastification/toastification.dart';

import '../../../support/owner_fakes.dart';
import '../../../support/real_phone.dart';

Future<void> _pumpApp(WidgetTester t) => pumpPhone(
      t,
      const Scaffold(body: Text('home')),
      toastHost: true,
      pages: [
        GetPage(name: OutingRouteNames.create, page: () => const Scaffold(body: Text('where'))),
        GetPage(name: AppRoutes.taxiList, page: () => const Scaffold(body: Text('taxi list'))),
        GetPage(name: AppRoutes.stayBrowse, page: () => const Scaffold(body: Text('stays page'))),
        GetPage(name: AppRoutes.taxiBrowse, page: () => const Scaffold(body: Text('taxi page'))),
      ],
    );

Future<void> _toast(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 100));
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> _clearToast(WidgetTester t) async {
  await t.pump(const Duration(seconds: 5));
  toastification.dismissAll(delayForAnimation: false);
  await t.pump(const Duration(seconds: 1));
  expect(t.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    await initTestStorage('open_place');
    await loadRealFonts();
  });

  late FakeAuth auth;

  setUp(() {
    toastification.managers.clear();
    Get.testMode = true;
    Get.put<TabConfigController>(FakeTabs());
    auth = FakeAuth();
    Get.put<AuthController>(auth);
  });
  tearDown(Get.reset);

  testWidgets('owner shell: Plan a trip opens nothing and never selects slot 2', (tester) async {
    auth.signIn(role: UserRoleKeys.stayOwner, stayStatus: 'Approved');
    await _pumpApp(tester);
    auth.openPlace(AppPlace.trips);
    await _toast(tester);
    expect(find.text(TravellerGateStrings.line), findsOneWidget);
    expect(find.text('where'), findsNothing);
    expect(auth.tabIndex.value, AppTabs.home);
    await _clearToast(tester);
  });

  testWidgets('owner shell: a taxi detail link does not push the list first', (tester) async {
    auth.signIn(role: UserRoleKeys.taxiDriver, taxiStatus: 'Approved');
    await _pumpApp(tester);
    auth.openPlace(AppPlace.taxi, detail: true);
    await tester.pumpAndSettle();
    expect(find.text('taxi list'), findsNothing);
    expect(auth.tabIndex.value, AppTabs.home);
  });

  testWidgets('seeker shell: Trips is a tab switch, Stays and Taxi push their pages', (tester) async {
    auth.signIn(role: UserRoleKeys.seeker);
    await _pumpApp(tester);
    auth.openPlace(AppPlace.trips);
    await tester.pump();
    expect(auth.tabIndex.value, AppTabs.trips);
    auth.openPlace(AppPlace.taxi);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.taxiBrowse);
    expect(find.text('taxi page'), findsOneWidget);
    expect(auth.tabIndex.value, AppTabs.trips);
    expect(find.text('where'), findsNothing);
  });

  testWidgets('seeker shell: an old openTab or switchToTab to Stays or Taxi lands on the pushed page', (tester) async {
    auth.signIn(role: UserRoleKeys.seeker);
    await _pumpApp(tester);
    auth.openTab(AppTabs.stays);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.stayBrowse);
    expect(auth.tabIndex.value, AppTabs.home);
    auth.switchToTab(AppTabs.stays);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.stayBrowse);
    Get.back();
    await tester.pumpAndSettle();
    auth.switchToTab(AppTabs.taxi);
    await tester.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.taxiBrowse);
    Get.back();
    await tester.pumpAndSettle();
    expect(find.text('taxi page'), findsNothing);
    expect(auth.tabIndex.value, AppTabs.home);
  });

  testWidgets('seeker shell: a kind turned off by admin goes Home and pushes nothing', (tester) async {
    auth.signIn(role: UserRoleKeys.seeker);
    (Get.find<TabConfigController>() as FakeTabs).setOff({'STAYS', 'TAXI'});
    await _pumpApp(tester);
    auth.tabIndex.value = AppTabs.trips;
    auth.openTab(AppTabs.stays);
    await tester.pumpAndSettle();
    expect(find.text('stays page'), findsNothing);
    expect(auth.tabIndex.value, AppTabs.home);
    auth.openPlace(AppPlace.taxi);
    await tester.pumpAndSettle();
    expect(find.text('taxi page'), findsNothing);
    expect(auth.canOpenRoute(AppRoutes.stayBrowse), isFalse);
    expect(auth.canOpenRoute(AppRoutes.taxiBrowse), isFalse);
  });

  testWidgets('seeker shell without traveller features keeps the Stays and Taxi tabs', (tester) async {
    auth.signIn(role: UserRoleKeys.stayOwner, stayStatus: 'Draft');
    await _pumpApp(tester);
    auth.switchToTab(AppTabs.stays);
    await tester.pumpAndSettle();
    expect(auth.tabIndex.value, AppTabs.stays);
    expect(find.text('stays page'), findsNothing);
  });

  test('openTab sets an intent the root takes once', () {
    auth.signIn(role: UserRoleKeys.stayOwner, stayStatus: 'Approved');
    auth.openTab(AppTabs.centre, intent: {'enquiryId': 'q1'});
    expect(auth.tabIndex.value, AppTabs.centre);
    expect(auth.takeIntent(AppTabs.hub), isNull);
    expect(auth.takeIntent(AppTabs.centre)?.args['enquiryId'], 'q1');
    expect(auth.takeIntent(AppTabs.centre), isNull);
  });
}
