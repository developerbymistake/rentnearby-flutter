import '../../../../config/error_messages.dart';
import '../../../taxi_driver/strings/taxi_work_strings.dart';
import '../../../trip/utils/taxi_result.dart';
import '../data/driver_request_repository.dart';
import '../models/driver_request_models.dart';

String? driverOfferMessage(TaxiResult<DriverOffer> r) => switch (r) {
      TaxiOk<DriverOffer>() => null,
      TaxiConfirmWindowPassed<DriverOffer>() => TaxiWorkStrings.timeToConfirmOver,
      TaxiOfferMissed<DriverOffer>() => TaxiWorkStrings.wentToNext,
      TaxiDatesAlreadyBooked<DriverOffer>() => TaxiWorkStrings.datesTaken,
      TaxiPaused<DriverOffer>() => TaxiWorkStrings.pausedNow,
      TaxiPlanLocked<DriverOffer>(:final message) => message ?? TaxiWorkStrings.didNotWork,
      _ => ErrorMessages.messageFor(r, fallback: TaxiWorkStrings.didNotWork),
    };
