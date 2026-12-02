import 'package:flutter/material.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import '../../../outings/outing_nav.dart';
import '../../../trip/trip_strings_mcb_a3.dart';
import '../journey_models.dart';

class JourneyTripStrip extends StatelessWidget {
  final SavedJourney journey;

  const JourneyTripStrip({super.key, required this.journey});

  @override
  Widget build(BuildContext context) {
    final j = journey;
    final day = j.tripTravelDay;
    final title = (j.tripTitle ?? '').trim();
    final text = day == null
        ? TripStringsMcbA3.partOfTrip
        : TripStringsMcbA3.partOf(title.isEmpty ? TripStringsMcbA3.partOfTrip : title, day);
    return JourneyTripCard3D(
      text: text.replaceAll('Day ', 'Day '),
      actionLabel: TripStringsMcbA3.openTrip,
      onAction: () {
        final id = j.tripId;
        if (id != null) OutingNav.openPage<void>(id);
      },
    );
  }
}
