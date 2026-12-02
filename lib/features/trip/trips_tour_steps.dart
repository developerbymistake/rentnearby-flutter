import 'package:iconsax/iconsax.dart';
import '../../config/tour_registry.dart';
import '../../navigation/tour_keys.dart';
import '../outings/outing_strings.dart';

List<TourStep> tripsTourSteps() => [
      TourStep(
        key: TourKeys.tripsPlanCard,
        icon: Iconsax.location,
        title: OutingStrings.tourPlanTitle,
        body: OutingStrings.tourPlanBody,
      ),
      TourStep(
        key: TourKeys.tripsEventCard,
        icon: Iconsax.people,
        title: OutingStrings.tourEventTitle,
        body: OutingStrings.tourEventBody,
      ),
    ];
