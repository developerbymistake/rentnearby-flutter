import 'package:bakhli/features/explore/explore_nav.dart';
import 'package:bakhli/features/explore/explore_route_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  test('seven frozen route names, all traveller-only, no duplicate', () {
    expect(ExploreRouteNames.all, ['/explore-search', '/explore-place', '/explore-results', '/city-plans', '/explore-plans', '/explore-destinations', '/people-near']);
    expect(ExploreRouteNames.all.toSet().length, 7);
    expect(ExploreRouteNames.travellerOnly, ExploreRouteNames.all.toSet());
  });

  test('argument readers are defensive', () {
    expect(ExploreNav.cityOf(const {}), isNull);
    expect(ExploreNav.cityOf({ExploreRouteArgs.cityKey: 0, ExploreRouteArgs.cityName: 'X'}), isNull);
    expect(ExploreNav.cityOf({ExploreRouteArgs.cityKey: 5, ExploreRouteArgs.cityName: '  '}), isNull);
    final c = ExploreNav.cityOf({ExploreRouteArgs.cityKey: 5, ExploreRouteArgs.cityName: 'Nainital'})!;
    expect((c.cityKey, c.name), (5, 'Nainital'));
    expect(ExploreNav.modeOf({ExploreRouteArgs.mode: 'trending'}), ExplorePlansMode.trending);
    expect(ExploreNav.modeOf('junk'), ExplorePlansMode.upcoming);
    expect(ExploreNav.fromOf({ExploreRouteArgs.from: DateTime(2026, 12, 11, 18)}), DateTime(2026, 12, 11));
    expect(ExploreNav.toOf({ExploreRouteArgs.to: '2026-12-26'}), DateTime(2026, 12, 26));
    expect(ExploreNav.toOf(const {}), isNull);
  });

  testWidgets('every open method pushes its route with the arguments', (t) async {
    final seen = <String, Map<String, dynamic>>{};
    GetPage page(String name) => GetPage(
          name: name,
          page: () {
            seen[name] = ExploreNav.args();
            return const SizedBox.shrink();
          },
        );
    await t.pumpWidget(GetMaterialApp(home: const SizedBox.shrink(), getPages: [for (final n in ExploreRouteNames.all) page(n)]));

    Future<void> go(Future<dynamic>? Function() open) async {
      open();
      await t.pumpAndSettle();
      Get.back<void>();
      await t.pumpAndSettle();
    }

    await go(ExploreNav.openSearch);
    await go(ExploreNav.openPlace);
    await go(() => ExploreNav.openResults(cityKey: 7, cityName: 'Manali', from: DateTime(2026, 12, 11), to: DateTime(2026, 12, 26)));
    await go(() => ExploreNav.openCityPlans(cityKey: 7, cityName: 'Manali'));
    await go(() => ExploreNav.openPlans(ExplorePlansMode.trending));
    await go(ExploreNav.openDestinations);
    await go(() => ExploreNav.openPeopleNear(cityKey: 9));

    expect(seen.keys.toSet(), ExploreRouteNames.all.toSet());
    expect(seen[ExploreRouteNames.results]![ExploreRouteArgs.cityKey], 7);
    expect(ExploreNav.fromOf(seen[ExploreRouteNames.results]), DateTime(2026, 12, 11));
    expect(ExploreNav.cityOf(seen[ExploreRouteNames.cityPlans])!.name, 'Manali');
    expect(ExploreNav.modeOf(seen[ExploreRouteNames.plans]), ExplorePlansMode.trending);
    expect(ExploreNav.cityKeyOf(seen[ExploreRouteNames.peopleNear]), 9);
  });

  testWidgets('people near without a teleport carries no city key', (t) async {
    Map<String, dynamic>? args;
    await t.pumpWidget(GetMaterialApp(home: const SizedBox.shrink(), getPages: [
      GetPage(name: ExploreRouteNames.peopleNear, page: () {
        args = ExploreNav.args();
        return const SizedBox.shrink();
      }),
    ]));
    ExploreNav.openPeopleNear();
    await t.pumpAndSettle();
    expect(args, isEmpty);
    expect(ExploreNav.cityKeyOf(args), isNull);
  });
}
