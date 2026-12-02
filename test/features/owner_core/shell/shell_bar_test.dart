import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/tab_shell.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/extra/template_nav.dart';
import 'package:bakhli/features/stay_owner/home/stay_owner_home_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/owner_fakes.dart';
import '../../../support/owner_sizes.dart';

Widget _bar(ShellKind kind, {int selected = AppTabs.home}) {
  final items = [
    for (final s in TabSlots.bar(TabShell.slots(kind)))
      TemplateNavItem(
        index: s.index,
        image: s.image,
        label: s.label,
        center: s.center,
        activeColor: s.activeColor,
        badge: s.badge?.call(),
        badgeColor: s.badgeColor,
      ),
  ];
  return Scaffold(
    body: const SizedBox.expand(),
    bottomNavigationBar: TemplateBottomBar(items: items, selectedIndex: selected, onTap: (_) {}, bottomInset: 0),
  );
}

void main() {
  setUpAll(() => initTestStorage('shell_bar_test'));
  late FakeAuth auth;

  void setUpShell({required String role, String? stay, String? taxi, int badge = 0, Set<String> off = const {}}) {
    Get.reset();
    Get.testMode = true;
    Get.put<TabConfigController>(FakeTabs(off: {...off}));
    auth = FakeAuth();
    Get.put<AuthController>(auth);
    auth.signIn(role: role, stayStatus: stay, taxiStatus: taxi);
    Get.put(StayOwnerHomeController()).centreBadge.value = badge;
  }

  tearDown(Get.reset);

  for (final badge in [0, 3, 12]) {
    testOwnerSizes(
      'stay owner bar, badge $badge',
      () => _bar(ShellKind.stayOwner, selected: AppTabs.centre),
      setUpEach: () => setUpShell(role: UserRoleKeys.stayOwner, stay: 'Approved', badge: badge),
      check: (tester, size, scale) async {
        for (final l in ['Home', 'My Stay', 'Enquiries', 'Jobs', 'Profile']) {
          expect(find.text(l), findsOneWidget);
        }
        expect(find.text('Explore'), findsNothing);
        expect(find.byKey(const ValueKey('nav_badge')), badge == 0 ? findsNothing : findsOneWidget);
        if (badge > 0) expect(find.text('$badge'), findsOneWidget);
      },
    );
  }

  testOwnerSizes(
    'stay owner 4-tab bar without Jobs',
    () => _bar(ShellKind.stayOwner),
    setUpEach: () => setUpShell(role: UserRoleKeys.stayOwner, stay: 'Approved', off: {AppTabKeys.jobs}),
    check: (tester, size, scale) async {
      expect(find.text('Jobs'), findsNothing);
      expect(find.text('Enquiries'), findsOneWidget);
    },
  );

  testOwnerSizes(
    'taxi driver bar',
    () => _bar(ShellKind.taxiDriver, selected: AppTabs.fourth),
    setUpEach: () => setUpShell(role: UserRoleKeys.taxiDriver, taxi: 'Approved'),
    check: (tester, size, scale) async {
      for (final l in ['Home', 'My Taxi', 'Requests', 'Bookings', 'Profile']) {
        expect(find.text(l), findsOneWidget);
      }
      expect(find.text('Explore'), findsNothing);
    },
  );

  testOwnerSizes(
    'seeker bar has Home, Explore, Trips and Profile',
    () => _bar(ShellKind.seeker),
    setUpEach: () => setUpShell(role: UserRoleKeys.seeker),
    check: (tester, size, scale) async {
      for (final l in ['Home', 'Explore', 'Trips', 'Profile']) {
        expect(find.text(l), findsOneWidget);
      }
      for (final l in ['Stays', 'Taxi']) {
        expect(find.text(l), findsNothing);
      }
      final items = tester.widget<TemplateBottomBar>(find.byType(TemplateBottomBar)).items;
      expect(items.map((i) => i.index), [AppTabs.home, AppTabs.happening, AppTabs.trips, AppTabs.profile]);
      expect(items.where((i) => i.center).map((i) => i.index), [AppTabs.trips]);
      expect(items[1].image, 'assets/images/design/travel3d/round_pushpin.png');
      expect(items[2].image, 'assets/images/design/travel3d/luggage.png');
      expect(items.map((i) => i.badge), everyElement(isNull));
      final home = tester.getCenter(find.text('Home')).dx;
      final happening = tester.getCenter(find.text('Explore')).dx;
      final profile = tester.getCenter(find.text('Profile')).dx;
      expect(home, lessThan(happening));
      expect(happening, lessThan(size.width / 2));
      expect(profile, greaterThan(size.width / 2));
    },
  );

  testOwnerSizes(
    'seeker bar without HAPPENING keeps Home, Trips and Profile',
    () => _bar(ShellKind.seeker),
    setUpEach: () => setUpShell(role: UserRoleKeys.seeker, off: {AppTabKeys.happening}),
    check: (tester, size, scale) async {
      expect(find.text('Explore'), findsNothing);
      final items = tester.widget<TemplateBottomBar>(find.byType(TemplateBottomBar)).items;
      expect(items.map((i) => i.index), [AppTabs.home, AppTabs.trips, AppTabs.profile]);
    },
  );
}
