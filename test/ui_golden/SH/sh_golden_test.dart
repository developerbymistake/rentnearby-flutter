import 'dart:io';

import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/home_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/notification_controller.dart';
import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/home/explore_search_pill.dart';
import 'package:bakhli/screens/home_screen.dart';
import 'package:bakhli/widgets/home_hero_carousel.dart';
import 'package:bakhli/widgets/nearby_item_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../features/explore/home/explore_home_kit.dart' show putExplore, fullHome;
import '../golden_support.dart';

class _Tabs extends TabConfigController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Home extends HomeController {
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  Future<void> reload() async {}
}

class _Notif extends NotificationController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Plan extends PlanController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Loc extends LocationController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

String _s(double s) => s == 1.0 ? '1.0' : '1.3';

void _golden(String name, Widget Function() build, {bool scroll = true}) {
  for (final scale in [1.0, 1.3]) {
    testWidgets('SH golden $name @${_s(scale)}', (t) async {
      setGoldenView(t);
      await t.pumpWidget(goldenHost(build(), scale: scale, scroll: scroll));
      await settleGolden(t);
      expect(t.takeException(), isNull);
      await expectLater(
        find.byKey(const ValueKey('golden_root')),
        matchesGoldenFile('goldens/${name}_${_s(scale)}.png'),
      );
    });
  }
}

void _registerHome() {
  Get.reset();
  Get.put<TabConfigController>(_Tabs());
  Get.put<AuthController>(_Auth());
  Get.put<LocationController>(_Loc());
  Get.put<HomeController>(_Home());
  Get.put<NotificationController>(_Notif());
  Get.put<PlanController>(_Plan());
  putExplore(home: fullHome());
}

Widget _homeHost(double scale) => GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: RepaintBoundary(key: const ValueKey('golden_root'), child: child!),
      ),
      home: const HomeScreen(),
    );

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      final dir = Directory.systemTemp.createTempSync('golden_gs');
      return dir.path;
    });
    await GetStorage.init();
    await loadGoldenFonts();
  });

  _golden(
    'nearby_rows',
    () => Column(children: [
      NearbyItemRow(
        thumbnailUrl: null,
        tag: 'FOR STAY',
        title: 'Deodar Valley Homestay With A Long Name',
        subtitle: 'Homestay · 2 km',
        caption: 'FROM',
        value: '₹1,800',
        unit: '/night',
        placeholderIcon: Icons.hotel,
        isFeatured: true,
        onTap: () {},
      ),
      NearbyItemRow(
        thumbnailUrl: null,
        tag: 'FOR STAY',
        title: 'Lake View Guest House',
        subtitle: 'Nainital',
        caption: 'FROM',
        value: 'On request',
        placeholderIcon: Icons.hotel,
        onTap: () {},
        actions: [
          NearbyRowAction(
            icon: const Icon(Icons.call_rounded, size: 18, color: DesignColors.primary),
            label: 'Call',
            color: DesignColors.primary,
            onTap: () {},
          ),
          NearbyRowAction(
            icon: const Icon(Icons.chat_bubble_rounded, size: 18, color: DesignColors.primary),
            label: 'Chat',
            color: DesignColors.primary,
            onTap: () {},
          ),
        ],
      ),
      const SizedBox(height: 12),
      NearbyItemRow(
        thumbnailUrl: null,
        tag: 'FOR STAY',
        title: 'Map preview row',
        subtitle: 'Homestay · 1.2 km',
        caption: 'FROM',
        value: '₹2,400',
        unit: '/night',
        placeholderIcon: Icons.hotel,
        elevated: true,
        onTap: () {},
      ),
    ]),
  );

  group('home', () {
    setUp(_registerHome);
    tearDown(Get.reset);

    for (final scale in [1.0, 1.3]) {
      testWidgets('SH golden owner_banners seeker @${_s(scale)}', (t) async {
        setGoldenView(t);
        await t.pumpWidget(GetMaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.theme,
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
            child: RepaintBoundary(
              key: const ValueKey('golden_root'),
              child: Container(color: goldenBg, alignment: Alignment.topCenter, child: child),
            ),
          ),
          home: const Scaffold(backgroundColor: goldenBg, body: SafeArea(child: HomeHeroCarousel())),
        ));
        await t.pump();
        await t.pump(const Duration(seconds: 2));
        expect(t.takeException(), isNull);
        await expectLater(
          find.byKey(const ValueKey('golden_root')),
          matchesGoldenFile('goldens/owner_banners_seeker_${_s(scale)}.png'),
        );
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('SH golden home_loading @${_s(scale)}', (t) async {
        putExplore(loading: true);
        setGoldenView(t, const Size(360, 1500));
        await t.pumpWidget(_homeHost(scale));
        await settleGolden(t);
        expect(t.takeException(), isNull);
        await expectLater(
          find.byKey(const ValueKey('golden_root')),
          matchesGoldenFile('goldens/home_loading_${_s(scale)}.png'),
        );
        await t.pumpWidget(const SizedBox());
      });

      testWidgets('SH golden home_loaded @${_s(scale)}', (t) async {
        setGoldenView(t, const Size(360, 1500));
        await t.pumpWidget(_homeHost(scale));
        await settleGolden(t);
        expect(t.takeException(), isNull);
        await expectLater(
          find.byKey(const ValueKey('golden_root')),
          matchesGoldenFile('goldens/home_loaded_${_s(scale)}.png'),
        );
        await t.pumpWidget(const SizedBox());
      });
    }

    testWidgets('home shows the search row first, no greeting, and keeps a bottom clearance above the bar', (t) async {
      setGoldenView(t);
      await t.pumpWidget(_homeHost(1.0));
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(find.textContaining('Hi,'), findsNothing);
      expect(find.text('Where to next?'), findsNothing);
      final pill = t.getBottomLeft(find.byKey(ExploreSearchPill.pillKey)).dy;
      final first = t.getTopLeft(find.text('Travellers You May Know')).dy;
      expect(pill, lessThan(first));
      final scroll = t.widget<SingleChildScrollView>(find.byType(SingleChildScrollView).first);
      expect((scroll.padding as EdgeInsets).bottom, greaterThanOrEqualTo(BarMetrics.bodyBottom(0)));
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('home clears a visible trip bar above the nav bar', (t) async {
      setGoldenView(t);
      await t.pumpWidget(GetMaterialApp(
        theme: AppTheme.theme,
        home: Scaffold(
          extendBody: true,
          body: const HomeScreen(),
          bottomNavigationBar: SizedBox(height: BarMetrics.boxHeight + 40),
        ),
      ));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      final scroll = t.widget<SingleChildScrollView>(find.byType(SingleChildScrollView).first);
      final bottom = (scroll.padding as EdgeInsets).bottom;
      expect(bottom, BarMetrics.boxHeight + 40 + BarMetrics.bodyGap);
      await t.pumpWidget(const SizedBox());
    });
  });
}
