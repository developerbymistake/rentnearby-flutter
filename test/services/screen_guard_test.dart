import 'dart:io';

import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:bakhli/features/friends/screens/friends_screen.dart';
import 'package:bakhli/features/outings/feed/outing_feed_screen.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/people/near/people_near_screen.dart';
import 'package:bakhli/features/profile_views/profile_views_screen.dart';
import 'package:bakhli/features/social/a/profile/traveller_profile_screen.dart';
import 'package:bakhli/services/screen_guard.dart';
import 'package:bakhli/services/system_settings_channel.dart';
import 'package:bakhli/services/top_route_observer.dart';
import 'package:bakhli/widgets/secure_area.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

const _channel = MethodChannel(SystemSettingsChannel.channelName);

const Map<String, Type> _protected = {
  OutingRouteNames.friends: FriendsScreen,
  OutingRouteNames.friendRequests: FriendsScreen,
  OutingRouteNames.feed: OutingFeedScreen,
  OutingRouteNames.profileViews: ProfileViewsScreen,
  AppRoutes.traveller: TravellerProfileScreen,
  ExploreRouteNames.peopleNear: PeopleNearScreen,
};

const List<String> _open = [
  AppRoutes.main,
  AppRoutes.chatConversation,
  AppRoutes.chatsList,
  OutingRouteNames.page,
  AppRoutes.tripExpenses,
  AppRoutes.tripExpense,
  ExploreRouteNames.cityPlans,
  ExploreRouteNames.results,
  AppRoutes.login,
  '/normal',
];

final List<MethodCall> _calls = [];

List<bool> get _flags => [for (final c in _calls) (c.arguments as Map)['on'] as bool];

final ValueNotifier<(bool, bool, bool)> _areas = ValueNotifier((false, false, false));

class _AreaPage extends StatelessWidget {
  const _AreaPage();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ValueListenableBuilder<(bool, bool, bool)>(
          valueListenable: _areas,
          builder: (_, v, _) => Column(
            children: [
              SecureArea(active: v.$1, child: const Text('one')),
              SecureArea(active: v.$2, child: const Text('two')),
              if (v.$3) const SecureArea(child: Text('three')),
            ],
          ),
        ),
      );
}

Future<void> _app(WidgetTester tester) async {
  await tester.pumpWidget(GetMaterialApp(
    navigatorObservers: [TopRouteObserver()],
    initialRoute: AppRoutes.main,
    getPages: [
      for (final name in {..._protected.keys, ..._open}) GetPage(name: name, page: () => Scaffold(body: Text('page $name'))),
      GetPage(name: '/area', page: () => const _AreaPage()),
    ],
  ));
  await tester.pumpAndSettle();
}

Future<void> _do(WidgetTester tester, Object? Function() action) async {
  action();
  await tester.pumpAndSettle();
}

Future<void> _push(WidgetTester tester, String route) => _do(tester, () => Get.toNamed<dynamic>(route, preventDuplicates: false));

Future<void> _back(WidgetTester tester) => _do(tester, () => Get.key.currentState!.pop());

Future<void> _resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pump();
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    _calls.clear();
    _areas.value = (false, false, false);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async {
      _calls.add(call);
      return true;
    });
    TopRouteObserver.debugReset();
    ScreenGuard.instance = ScreenGuard()..start();
  });

  tearDown(() {
    ScreenGuard.instance.dispose();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    Get.reset();
  });

  test('19-b: the protected list is exactly the six routes and each is registered with its people screen', () {
    expect(ScreenGuard.protectedRoutes, _protected.keys.toSet());
    for (final e in _protected.entries) {
      final page = AppRoutes.routes.singleWhere((p) => p.name == e.key);
      expect(page.page().runtimeType, e.value, reason: e.key);
    }
  });

  test('19-b: no protected screen is built outside its route file, so every entry goes through a protected name', () {
    const builtIn = {
      'FriendsScreen': 'lib/features/friends/friends_pages.dart',
      'ProfileViewsScreen': 'lib/features/friends/friends_pages.dart',
      'OutingFeedScreen': 'lib/features/outings/page_routes.dart',
      'TravellerProfileScreen': 'lib/features/social/a/social_pages_a.dart',
      'PeopleNearScreen': 'lib/features/people/people_routes.dart',
    };
    final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')).toList();
    for (final e in builtIn.entries) {
      final call = RegExp('(?<![A-Za-z_])${e.key}\\(');
      final declaration = RegExp('class ${e.key} ');
      final users = [
        for (final f in files)
          if (call.hasMatch(f.readAsStringSync()) && !declaration.hasMatch(f.readAsStringSync())) f.path.replaceAll('\\', '/'),
      ];
      expect(users, [e.value], reason: e.key);
    }
  });

  test('19-c: only the guard calls the channel method', () {
    final users = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && f.readAsStringSync().contains('setSecure(')) f.path.replaceAll('\\', '/'),
    ]..sort();
    expect(users, ['lib/services/screen_guard.dart', 'lib/services/system_settings_channel.dart']);
  });

  for (final route in _protected.keys) {
    testWidgets('19-d: $route turns the block on, back turns it off', (tester) async {
      await _app(tester);
      expect(_calls, isEmpty);
      await _push(tester, route);
      expect(_calls.single.method, 'setSecure');
      expect(_calls.single.arguments, {'on': true});
      await _back(tester);
      expect(_flags, [true, false]);
    });
  }

  testWidgets('19-d: Home, chat, trip page, expenses, city plans and the search page never call the channel', (tester) async {
    await _app(tester);
    for (final route in _open) {
      await _push(tester, route);
    }
    expect(_calls, isEmpty);
  });

  testWidgets('19-d: a normal page over a protected one turns it off, back turns it on', (tester) async {
    await _app(tester);
    await _push(tester, AppRoutes.traveller);
    await _push(tester, AppRoutes.chatConversation);
    expect(_flags, [true, false]);
    await _back(tester);
    expect(_flags, [true, false, true]);
    await _do(tester, () => tester.binding.handlePopRoute());
    expect(_flags, [true, false, true, false]);
  });

  testWidgets('19-d: sheets and dialogs over a protected page keep it on', (tester) async {
    await _app(tester);
    await _push(tester, OutingRouteNames.feed);
    await _do(tester, () => Get.bottomSheet<void>(const SizedBox(height: 100, child: Text('sheet'))));
    await _do(tester, () => Get.dialog<void>(const AlertDialog(content: Text('dialog'))));
    expect(find.text('dialog'), findsOneWidget);
    await _back(tester);
    await _back(tester);
    expect(find.text('sheet'), findsNothing);
    expect(_flags, [true]);
  });

  testWidgets('19-d: a full page pushed from a sheet turns it off, closing it turns it on', (tester) async {
    await _app(tester);
    await _push(tester, OutingRouteNames.friends);
    await _do(tester, () => Get.bottomSheet<void>(const SizedBox(height: 100, child: Text('sheet'))));
    await _do(tester, () => Get.key.currentState!.push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const Scaffold(body: Text('calendar')))));
    expect(_flags, [true, false]);
    await _back(tester);
    expect(find.text('sheet'), findsOneWidget);
    expect(_flags, [true, false, true]);
  });

  testWidgets('19-d: logout from a sheet over a protected page turns it off', (tester) async {
    await _app(tester);
    await _push(tester, OutingRouteNames.friends);
    await _push(tester, AppRoutes.traveller);
    await _do(tester, () => Get.bottomSheet<void>(const SizedBox(height: 100, child: Text('sheet'))));
    await _do(tester, () => Get.offAllNamed<dynamic>(AppRoutes.login));
    expect(_flags, [true, false]);
    await _resume(tester);
    expect(_flags.last, isFalse);
  });

  testWidgets('19-d: replacing the top page switches the block with it', (tester) async {
    await _app(tester);
    await _push(tester, OutingRouteNames.feed);
    await _do(tester, () => Get.offNamed<dynamic>('/normal'));
    expect(_flags, [true, false]);
    await _do(tester, () => Get.offNamed<dynamic>(ExploreRouteNames.peopleNear));
    expect(_flags, [true, false, true]);
  });

  testWidgets('19-d: removing or replacing a covered page changes nothing', (tester) async {
    await _app(tester);
    await _push(tester, AppRoutes.traveller);
    final covered = TopRouteObserver.topPage!;
    await _push(tester, '/normal');
    expect(_flags, [true, false]);
    await _do(tester, () {
      Get.key.currentState!.replace<dynamic>(oldRoute: covered, newRoute: MaterialPageRoute<dynamic>(settings: const RouteSettings(name: OutingRouteNames.feed), builder: (_) => const Scaffold()));
      return null;
    });
    expect(_flags, [true, false], reason: 'the replaced page is still covered');
    await _back(tester);
    expect(_flags, [true, false, true]);
  });

  testWidgets('19-d: two people pages stacked make one call; it stays on until the last one leaves', (tester) async {
    await _app(tester);
    await _push(tester, AppRoutes.traveller);
    await _push(tester, AppRoutes.traveller);
    await _push(tester, OutingRouteNames.friends);
    await _back(tester);
    await _back(tester);
    expect(_flags, [true]);
    await _back(tester);
    expect(_flags, [true, false]);
  });

  testWidgets('19-d: app resume sends the current value again', (tester) async {
    await _app(tester);
    await _resume(tester);
    expect(_flags, [false]);
    await _push(tester, OutingRouteNames.profileViews);
    await _resume(tester);
    expect(_flags, [false, true, true]);
  });

  testWidgets('19-c/d: a SecureArea counts only while active and its page is on top', (tester) async {
    await _app(tester);
    await _push(tester, '/area');
    expect(_calls, isEmpty);
    await _do(tester, () => _areas.value = (true, false, false));
    expect(_flags, [true]);
    await _push(tester, OutingRouteNames.page);
    expect(_flags, [true, false], reason: 'a push tap opening the trip page covers the area');
    await _back(tester);
    expect(_flags, [true, false, true]);
    await _do(tester, () => _areas.value = (false, false, false));
    expect(_flags, [true, false, true, false]);
  });

  testWidgets('19-d: areas are counted, so it goes off only when the last one is released or disposed', (tester) async {
    await _app(tester);
    await _push(tester, '/area');
    await _do(tester, () => _areas.value = (true, true, true));
    await _do(tester, () => _areas.value = (false, true, true));
    await _do(tester, () => _areas.value = (false, false, true));
    expect(_flags, [true]);
    await _do(tester, () => _areas.value = (false, false, false));
    expect(_flags, [true, false], reason: 'the third area left the tree');
  });

  testWidgets('19-d: leaving or logging out of a page with an active SecureArea turns it off', (tester) async {
    await _app(tester);
    await _push(tester, '/area');
    await _do(tester, () => _areas.value = (true, false, false));
    await _back(tester);
    expect(_flags, [true, false]);
    _areas.value = (false, false, false);
    await _push(tester, '/area');
    await _do(tester, () => _areas.value = (true, false, false));
    await _do(tester, () => Get.offAllNamed<dynamic>(AppRoutes.login));
    expect(_flags, [true, false, true, false]);
    await _resume(tester);
    expect(_flags.last, isFalse);
  });

  test('19-a: setSecure sends the flag on the system settings channel', () async {
    expect(await SystemSettingsChannel.instance.setSecure(true), isTrue);
    expect(await SystemSettingsChannel.instance.setSecure(false), isTrue);
    expect(_calls.map((c) => c.method), ['setSecure', 'setSecure']);
    expect(_calls.map((c) => c.arguments), [
      {'on': true},
      {'on': false},
    ]);
  });

  test('19-a: a missing plugin or a platform error is swallowed', () async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    expect(await SystemSettingsChannel.instance.setSecure(true), isFalse);
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async => throw PlatformException(code: 'x'));
    expect(await SystemSettingsChannel.instance.setSecure(true), isFalse);
  });
}
