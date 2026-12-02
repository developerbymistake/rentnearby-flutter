import 'package:bakhli/config/app_constants.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/tour_registry.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/navigation/tour_keys.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('registry has one entry: Trips tab, seeker shell, key tour_trips_seen_v2', () {
    expect(tourRegistry.keys, [AppTabs.trips]);
    final tour = tourRegistry[AppTabs.trips]!;
    expect(tour.tabIndex, AppTabs.trips);
    expect(tour.shell, ShellKind.seeker);
    expect(tour.storageKey, 'tour_trips_seen_v2');
    expect(tour.storageKey, AppConstants.tourTripsSeenKey);
    expect(tour.label, 'Trips Tour');
  });

  test('exactly two steps on the two top tiles: Plan a trip (WHERE TO NEXT?), then Create an event (CREATE EVENT)', () {
    final steps = tourRegistry[AppTabs.trips]!.steps;
    expect(steps.length, 2);
    expect(steps[0].key, TourKeys.tripsPlanCard);
    expect(steps[0].title, 'Plan a trip');
    expect(steps[0].body, OutingStrings.tourPlanBody);
    expect(steps[1].key, TourKeys.tripsEventCard);
    expect(steps[1].title, 'Create an event');
    expect(steps[1].body, OutingStrings.tourEventBody);
  });

  test('tourForTab is null for every other tab and for owner shells', () {
    for (final tab in [AppTabs.home, AppTabs.stays, AppTabs.taxi, AppTabs.profile]) {
      for (final shell in ShellKind.values) {
        expect(tourForTab(tab, shell), isNull, reason: 'tab $tab $shell');
      }
    }
    expect(tourForTab(AppTabs.trips, ShellKind.stayOwner), isNull);
    expect(tourForTab(AppTabs.trips, ShellKind.taxiDriver), isNull);
    expect(tourForTab(AppTabs.trips, ShellKind.seeker), same(tourRegistry[AppTabs.trips]));
  });
}
