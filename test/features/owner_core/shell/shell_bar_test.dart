import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/tab_shell.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/extra/art_3d.dart';
import 'package:bakhli/design/extra/template_nav.dart';
import 'package:bakhli/features/social/c/chat/rooms_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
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
        expect(find.text('Nearby'), findsNothing);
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
      expect(find.text('Nearby'), findsNothing);
    },
  );

  testOwnerSizes(
    'seeker bar has Home, Nearby, Trips, Chats and Profile',
    () => _bar(ShellKind.seeker),
    setUpEach: () => setUpShell(role: UserRoleKeys.seeker),
    check: (tester, size, scale) async {
      for (final l in ['Home', 'Nearby', 'Trips', 'Chats', 'Profile']) {
        expect(find.text(l), findsOneWidget);
      }
      for (final l in ['Stays', 'Taxi']) {
        expect(find.text(l), findsNothing);
      }
      final items = tester.widget<TemplateBottomBar>(find.byType(TemplateBottomBar)).items;
      expect(items.map((i) => i.index), [AppTabs.home, AppTabs.happening, AppTabs.trips, AppTabs.chats, AppTabs.profile]);
      expect(items.where((i) => i.center).map((i) => i.index), [AppTabs.trips]);
      expect(items[1].image, 'assets/images/design/travel3d/round_pushpin.png');
      expect(items[2].image, 'assets/images/design/travel3d/luggage.png');
      expect(items[3].image, 'assets/images/design/travel3d/speech_balloon.png');
      expect(items.map((i) => i.badge), [null, null, null, 0, null]);
      expect(find.byKey(const ValueKey('nav_badge')), findsNothing);
      final home = tester.getCenter(find.text('Home')).dx;
      final happening = tester.getCenter(find.text('Nearby')).dx;
      final chats = tester.getCenter(find.text('Chats')).dx;
      final profile = tester.getCenter(find.text('Profile')).dx;
      expect(home, lessThan(happening));
      expect(happening, lessThan(size.width / 2));
      expect(chats, greaterThan(size.width / 2));
      expect(chats, lessThan(profile));
    },
  );

  testOwnerSizes(
    'seeker bar without HAPPENING keeps Home, Trips and Profile',
    () => _bar(ShellKind.seeker),
    setUpEach: () => setUpShell(role: UserRoleKeys.seeker, off: {AppTabKeys.happening}),
    check: (tester, size, scale) async {
      expect(find.text('Nearby'), findsNothing);
      final items = tester.widget<TemplateBottomBar>(find.byType(TemplateBottomBar)).items;
      expect(items.map((i) => i.index), [AppTabs.home, AppTabs.trips, AppTabs.chats, AppTabs.profile]);
    },
  );

  for (final (total, shown) in [(7, '7'), (99, '99'), (100, '99+'), (1500, '99+')]) {
    testOwnerSizes(
      'traveller Chats tab badge shows $shown for $total unread',
      () => _bar(ShellKind.seeker),
      setUpEach: () {
        setUpShell(role: UserRoleKeys.seeker);
        Get.put(RoomsController(myId: () => 'me')).unread.value = ChatUnread(people: total, trips: 0, requests: 0, total: total);
      },
      check: (tester, size, scale) async {
        final badge = find.byKey(const ValueKey('nav_badge'));
        expect(badge, findsOneWidget);
        expect(find.descendant(of: badge, matching: find.text(shown)), findsOneWidget);
        expect(find.descendant(of: find.byKey(const ValueKey('nav_tab_${AppTabs.chats}')), matching: badge), findsOneWidget);
        final icon = tester.getRect(find.descendant(of: find.byKey(const ValueKey('nav_tab_${AppTabs.chats}')), matching: find.byType(Art3D)));
        // The badge never reaches further into the icon than a one-digit badge does.
        if (total > 99) expect(tester.getRect(badge).left, greaterThanOrEqualTo(icon.center.dx + 5));
      },
    );
  }

  testOwnerSizes(
    'owner shells have no Chats tab',
    () => _bar(ShellKind.taxiDriver),
    setUpEach: () => setUpShell(role: UserRoleKeys.taxiDriver, taxi: 'Approved'),
    check: (tester, size, scale) async {
      expect(find.text('Chats'), findsNothing);
      final items = tester.widget<TemplateBottomBar>(find.byType(TemplateBottomBar)).items;
      expect(items.map((i) => i.index), isNot(contains(AppTabs.chats)));
    },
  );
}
