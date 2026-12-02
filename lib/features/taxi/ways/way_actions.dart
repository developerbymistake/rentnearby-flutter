import 'package:get/get.dart';
import 'package:flutter/widgets.dart';
import '../../../navigation/traveller_gate.dart';
import '../journeys/journey_models.dart';
import '../journeys/journeys_controller.dart';
import 'models/taxi_ways_models.dart';
import 'taxi_ways_navigation.dart';

class WayActions {
  WayActions({
    required this.tripId,
    this.tripRole,
    this.tripLegIndex,
    required this.date,
    required this.people,
    required this.chosenOf,
    required this.busy,
  });

  final String? tripId;
  final String? tripRole;
  final int? tripLegIndex;
  final DateTime Function() date;
  final int Function() people;
  final Map<int, WayDriver> Function(String planKey) chosenOf;
  final RxSet<String> busy;

  bool get forTrip => tripId != null && JourneyOpenArgs.stepRoles.contains(tripRole);

  bool get forSegment => tripId != null && tripLegIndex != null;

  Future<SavedJourney?> saveIfNeeded(WayPlan plan, {bool quiet = false}) async {
    if (!TravellerGate.allowed) {
      TravellerGate.tell();
      return null;
    }
    return JourneysController.ensure().saveIfNeeded(
      quiet: quiet,
      plan: plan,
      chosen: chosenOf(plan.planKey),
      date: date(),
      people: people(),
      fromName: plan.from.name,
      fromLat: plan.from.lat,
      fromLng: plan.from.lng,
      toName: plan.to.name,
      toLat: plan.to.lat,
      toLng: plan.to.lng,
    );
  }

  Future<void> saveJourney(WayPlan plan) async {
    if (busy.contains(plan.planKey)) return;
    busy.add(plan.planKey);
    try {
      final saved = await saveIfNeeded(plan);
      if (saved != null) TaxiWaysNavigation.openSavedJourney(saved.id);
    } finally {
      busy.remove(plan.planKey);
    }
  }

  Future<void> useForTrip(WayPlan plan, {BuildContext? context}) => saveJourney(plan);
}
