import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/offline_copy.dart';
import 'package:bakhli/config/tab_shell.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/extra/template_nav.dart';
import 'package:bakhli/widgets/global_location_gates.dart';
import 'package:bakhli/widgets/location_gate_actions.dart';
import 'package:bakhli/widgets/tab_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/owner_fakes.dart';
import '../../support/owner_sizes.dart';
import '../../support/real_phone.dart';

class _Loc extends LocationController {
  final calls = <String>[];

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> recheckGps() async => calls.add('gps');

  @override
  Future<void> recheckLocationPermission() async => calls.add('permission');

  @override
  Future<void> refreshOnResume({bool force = false}) async => calls.add('area force=$force');
}

Widget _bar(ShellKind kind) => Scaffold(
      body: const SizedBox.expand(),
      bottomNavigationBar: TemplateBottomBar(
        items: [
          for (final s in TabSlots.bar(TabShell.slots(kind)))
            TemplateNavItem(index: s.index, image: s.image, label: s.label, center: s.center, activeColor: s.activeColor, badge: s.badge?.call()),
        ],
        selectedIndex: AppTabs.happening,
        onTap: (_) {},
        bottomInset: 0,
      ),
    );

const _longPlace = 'in Pithoragarh and the very long district name that never fits';

Widget _header() => TabHeaderFrame(
      title: "What's Happening",
  subtitle: null,
      color: Colors.white,
      subtitleChild: Row(children: [
        Container(key: const ValueKey('pin_dot'), width: 8, height: 8, color: Colors.green),
        const SizedBox(width: 6),
        const Flexible(child: Text(_longPlace)),
      ]),
      child: const SizedBox.expand(),
    );

void main() {
  setUpAll(() => initTestStorage('happening_shell_test'));

  late FakeTabs tabs;
  late FakeAuth auth;

  void setUpShell({String role = UserRoleKeys.seeker, String? stay, String? taxi, Set<String> off = const {}}) {
    Get.reset();
    Get.testMode = true;
    tabs = FakeTabs(off: {...off});
    Get.put<TabConfigController>(tabs);
    auth = FakeAuth();
    Get.put<AuthController>(auth);
    auth.signIn(role: role, stayStatus: stay, taxiStatus: taxi);
  }

  tearDown(() {
    OfflineCopy.clear();
    Get.reset();
  });

  group('slots', () {
    setUp(setUpShell);

    test('every shell lists AppTabs.count positional slots', () {
      expect(AppTabs.happening, 5);
      expect(AppTabs.chats, 6);
      expect(AppTabs.count, 7);
      expect(AppTabs.tabKeys[AppTabs.happening], 'HAPPENING');
      expect(AppTabs.tabKeys[AppTabs.chats], 'CHATS');
      expect(AppTabKeys.happening, 'HAPPENING');
      for (final kind in ShellKind.values) {
        final slots = TabShell.slots(kind);
        expect(slots, hasLength(AppTabs.count), reason: '$kind');
        for (var i = 0; i < slots.length; i++) {
          expect(slots[i].index, i, reason: '$kind $i');
        }
      }
    });

    test('traveller bar: Home, Nearby, Trips (centre), Chats, Profile', () {
      final bar = TabSlots.bar(TabShell.slots(ShellKind.seeker));
      expect(bar.map((s) => s.index), [AppTabs.home, AppTabs.happening, AppTabs.trips, AppTabs.chats, AppTabs.profile]);
      expect(bar.map((s) => s.label), ['Home', 'Nearby', 'Trips', 'Chats', 'Profile']);
      expect(bar.where((s) => s.center).single.index, AppTabs.trips);
      final happening = TabShell.slots(ShellKind.seeker)[AppTabs.happening];
      expect(happening.image, 'assets/images/design/travel3d/round_pushpin.png');
      expect(happening.rootTag, 'happening');
      expect(happening.badge, isNull);
      expect(happening.activeColor, isNull);
      expect(happening.navOrder, 1);
    });

    test('G25: the Home label follows the admin tab config name', () {
      Get.delete<TabConfigController>(force: true);
      Get.put<TabConfigController>(_NamedTabs({'HOME': 'Start'}));
      final bar = TabSlots.bar(TabShell.slots(ShellKind.seeker));
      expect(bar.first.index, AppTabs.home);
      expect(bar.first.label, 'Start');
    });

    test('navOrder defaults to the index', () {
      for (final s in TabShell.slots(ShellKind.seeker)) {
        if (s.index != AppTabs.happening && s.index != AppTabs.chats) expect(s.navOrder, s.index);
      }
    });

    test('a re-tap without a Happening controller is safe', () {
      final slot = TabShell.slots(ShellKind.seeker)[AppTabs.happening];
      expect(() => slot.onTap!(true), returnsNormally);
      expect(() => slot.onTap!(false), returnsNormally);
    });
  });

  test('owner shells never show Happening', () {
    for (final (role, stay, taxi, kind) in [
      (UserRoleKeys.stayOwner, 'Approved', null, ShellKind.stayOwner),
      (UserRoleKeys.taxiDriver, null, 'Approved', ShellKind.taxiDriver),
    ]) {
      setUpShell(role: role, stay: stay, taxi: taxi);
      expect(auth.shellKind.value, kind);
      expect(TabShell.isActive(kind, AppTabs.happening), isFalse);
      expect(TabSlots.bar(TabShell.slots(kind)).map((s) => s.index), isNot(contains(AppTabs.happening)));
      expect(TabSlots.bar(TabShell.slots(kind)).map((s) => s.index), [0, 1, 2, if (TabShell.isActive(kind, AppTabs.fourth)) 3, 4]);
      auth.switchToTab(AppTabs.happening);
      expect(auth.tabIndex.value, AppTabs.home);
    }
  });

  test('a seeker-shell non-traveller (hub inactive) has no Happening', () {
    setUpShell(role: UserRoleKeys.stayOwner, stay: 'Draft');
    expect(auth.shellKind.value, ShellKind.seeker);
    expect(auth.canUseTravellerFeatures, isFalse);
    expect(TabShell.isActive(ShellKind.seeker, AppTabs.happening), isFalse);
    expect(TabSlots.bar(TabShell.slots(ShellKind.seeker)).map((s) => s.label), isNot(contains('Nearby')));
  });

  test('the admin turns HAPPENING off while the user is on it: the tab leaves for home', () {
    setUpShell();
    auth.switchToTab(AppTabs.happening);
    expect(auth.tabIndex.value, AppTabs.happening);
    tabs.setOff({AppTabKeys.happening});
    // Same rule as MainScreen's tab config worker.
    if (!TabShell.isActive(ShellKind.seeker, auth.tabIndex.value)) auth.switchToTab(AppTabs.home);
    expect(auth.tabIndex.value, AppTabs.home);
    auth.switchToTab(AppTabs.happening);
    expect(auth.tabIndex.value, AppTabs.home);
    expect(TabSlots.bar(TabShell.slots(ShellKind.seeker)).map((s) => s.index), [AppTabs.home, AppTabs.trips, AppTabs.chats, AppTabs.profile]);
  });

  group('gates', () {
    setUp(setUpShell);

    test('Happening, a traveller Home and Chats skip the district gate at the main root, Profile does not', () {
      auth.tabIndex.value = AppTabs.happening;
      expect(GlobalLocationGates.areaExempt('/main'), isTrue);
      auth.tabIndex.value = AppTabs.home;
      expect(GlobalLocationGates.areaExempt('/main'), isTrue);
      auth.tabIndex.value = AppTabs.chats;
      expect(GlobalLocationGates.areaExempt('/main'), isTrue);
      auth.tabIndex.value = AppTabs.profile;
      expect(GlobalLocationGates.areaExempt('/main'), isFalse);
    });

    test('Home of every other shell keeps the district gate', () {
      for (final (role, stay, taxi) in [
        (UserRoleKeys.stayOwner, 'Draft', null),
        (UserRoleKeys.stayOwner, 'Approved', null),
        (UserRoleKeys.taxiDriver, null, 'Approved'),
      ]) {
        setUpShell(role: role, stay: stay, taxi: taxi);
        auth.tabIndex.value = AppTabs.home;
        expect(GlobalLocationGates.areaExempt('/main'), isFalse, reason: '$role $stay $taxi');
      }
    });

    test('the offline gate is hidden on Happening only with a saved copy', () {
      auth.tabIndex.value = AppTabs.happening;
      expect(GlobalLocationGates.offlineExempt('/main'), isFalse);
      OfflineCopy.set(AppTabs.happening, true);
      expect(OfflineCopy.has(AppTabs.happening), isTrue);
      expect(GlobalLocationGates.offlineExempt('/main'), isTrue);
      auth.tabIndex.value = AppTabs.home;
      expect(GlobalLocationGates.offlineExempt('/main'), isFalse);
    });

    testWidgets('OfflineCopy.set is idempotent and reactive', (t) async {
      var builds = 0;
      await t.pumpWidget(MaterialApp(home: Obx(() {
        builds++;
        return Text(OfflineCopy.has(AppTabs.happening) ? 'copy' : 'none');
      })));
      expect(find.text('none'), findsOneWidget);
      OfflineCopy.set(AppTabs.happening, true);
      OfflineCopy.set(AppTabs.happening, true);
      await t.pump();
      expect(find.text('copy'), findsOneWidget);
      expect(builds, 2);
      OfflineCopy.set(AppTabs.happening, false);
      await t.pump();
      expect(find.text('none'), findsOneWidget);
      expect(builds, 3);
    });
  });

  group('LocationGateActions', () {
    late _Loc loc;
    setUp(() {
      Get.reset();
      loc = _Loc();
    });

    test('labels and actions follow GPS and permission state', () {
      loc.gpsEnabled.value = false;
      loc.locationPermissionGranted.value = true;
      expect(LocationGateActions.permissionIssue(loc), isFalse);
      expect(LocationGateActions.enable(loc).label, 'Enable Location');
      final gps = LocationGateActions.recheckGps(loc);
      expect(gps.label, 'Check Again');
      gps.onTap();
      loc.gpsEnabled.value = true;
      loc.locationPermissionGranted.value = false;
      loc.permissionBlocked.value = true;
      expect(LocationGateActions.permissionIssue(loc), isTrue);
      expect(LocationGateActions.enable(loc).label, 'Open Settings');
      loc.permissionBlocked.value = false;
      expect(LocationGateActions.enable(loc).label, 'Allow Location');
      LocationGateActions.recheckGps(loc).onTap();
      final area = LocationGateActions.recheckArea(loc);
      expect(area.label, 'Check Again');
      area.onTap();
      expect(loc.calls, ['gps', 'permission', 'area force=true']);
    });

    test('gate strings are unchanged', () {
      expect(LocationGateActions.areaTitle, 'Area Not Supported Yet');
      expect(LocationGateActions.areaLine, "Bakhli hasn't reached your area yet. Contact admin to register your district.");
      expect(LocationGateActions.gpsTitle, 'Location Required');
      expect(LocationGateActions.permissionTitle, 'Location Permission Required');
    });

    for (final permission in [false, true]) {
      testWidgets('global GPS gate renders the shared labels (permission issue: $permission)', (t) async {
        Get.put<LocationController>(loc);
        loc.gpsEnabled.value = permission;
        loc.locationPermissionGranted.value = !permission;
        loc.permissionBlocked.value = permission;
        GlobalLocationGates.notifyReady();
        await pumpPhone(t, const GlobalLocationGates(child: Scaffold(body: SizedBox.expand())), size: const Size(320, 640), textScale: 1.3);
        expect(t.takeException(), isNull);
        expect(find.text(permission ? 'Location Permission Required' : 'Location Required'), findsOneWidget);
        expect(find.text(permission ? 'Open Settings' : 'Enable Location'), findsOneWidget);
        await t.tap(find.text('Check Again'));
        expect(loc.calls, [permission ? 'permission' : 'gps']);
      });
    }

    testWidgets('global area gate renders the shared labels', (t) async {
      Get.put<LocationController>(loc);
      loc.districtUnavailable.value = true;
      GlobalLocationGates.notifyReady();
      await pumpPhone(t, const GlobalLocationGates(child: Scaffold(body: SizedBox.expand())), size: const Size(320, 640), textScale: 1.3);
      expect(t.takeException(), isNull);
      expect(find.text('Area Not Supported Yet'), findsOneWidget);
      await t.tap(find.text('Check Again'));
      expect(loc.calls, ['area force=true']);
    });
  });

  group('TabHeaderFrame.subtitleChild', () {
    tearDown(Get.reset);

    test('subtitle and subtitleChild together are refused', () {
      expect(
        () => TabHeaderFrame(title: 't', subtitle: 's', subtitleChild: const SizedBox(), color: Colors.white, child: const SizedBox()),
        throwsAssertionError,
      );
    });

    for (final scale in [1.0, 1.3]) {
      testWidgets('renders in the subtitle slot at 320 wide with one line and ellipsis @$scale', (t) async {
        await pumpPhone(t, Scaffold(body: _header()), size: const Size(320, 640), textScale: scale);
        expect(t.takeException(), isNull);
        expect(find.byKey(const ValueKey('pin_dot')), findsOneWidget);
        final title = t.getBottomLeft(find.text("What's Happening")).dy;
        expect(t.getTopLeft(find.text(_longPlace)).dy, greaterThanOrEqualTo(title));
        final p = t.renderObject<RenderParagraph>(find.text(_longPlace));
        expect(p.maxLines, 1);
        expect(p.overflow, TextOverflow.ellipsis);
        expect(p.didExceedMaxLines, isTrue);
      });
    }

    testWidgets('the String subtitle still works', (t) async {
      await pumpPhone(
        t,
        const Scaffold(body: TabHeaderFrame(title: 'Stays', subtitle: 'Find stays near you', color: Colors.white, child: SizedBox.expand())),
        size: const Size(320, 640),
      );
      expect(find.text('Find stays near you'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  testOwnerSizes(
    'traveller 5-item bar renders without overflow',
    () => _bar(ShellKind.seeker),
    setUpEach: setUpShell,
    check: (t, size, scale) async {
      final items = t.widget<TemplateBottomBar>(find.byType(TemplateBottomBar)).items;
      expect(items.map((i) => i.label), ['Home', 'Nearby', 'Trips', 'Chats', 'Profile']);
      expect(t.getCenter(find.text('Nearby')).dx, lessThan(size.width / 2));
      expect(t.getCenter(find.text('Chats')).dx, greaterThan(size.width / 2));
      expect(t.getCenter(find.text('Chats')).dx, lessThan(t.getCenter(find.text('Profile')).dx));
    },
  );
}

class _NamedTabs extends FakeTabs {
  _NamedTabs(this.names);

  final Map<String, String> names;

  @override
  String displayName(String tabKey, String fallback) => names[tabKey] ?? fallback;
}
