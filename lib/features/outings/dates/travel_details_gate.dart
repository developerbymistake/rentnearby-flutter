import 'package:flutter/widgets.dart';

import '../data/outing_errors.dart';
import '../models/outing_models.dart';
import '../outing_nav.dart';

typedef TravelMode = TravelPurpose;

/// The ONE place that knows a taxi or stay needs exact dates (07 D14): a rough plan opens the travel details screen
/// (14f / 14k) first; a server `TripDatesRequired` opens the same screen and the call is retried once.
abstract final class TravelDetailsGate {
  static Future<bool?> Function(String tripId, TravelMode mode) open = _openScreen;

  // GetX builds the named route as GetPageRoute<dynamic>: push untyped and type-check the popped value here.
  static Future<bool?> _openScreen(String tripId, TravelMode mode) async {
    final Object? saved = await OutingNav.openTravelDetails(tripId, mode);
    return saved is bool ? saved : null;
  }

  /// True when the flow may go on: exact dates (and for an event, a taxi). A stay never runs for an event; a ride takes
  /// only a stay, on its one fixed night (no dates step).
  static Future<bool> ensureExact(BuildContext context, Outing outing, TravelMode mode) async {
    if (outing.isEvent) return mode == TravelPurpose.taxi;
    if (outing.isRide) return mode == TravelPurpose.stay;
    if (outing.when is OutingExact) return true;
    return await open(outing.tripId, mode) == true;
  }

  static bool isDatesRequired(OutingFailure? f) => f is OutingDatesRefused && f.type == OutingErrorTypes.tripDatesRequired;

  static bool isDatesRequiredType(String? type) => type == OutingErrorTypes.tripDatesRequired;

  /// Runs [call]; when it answers `TripDatesRequired` ([needsDates]), opens the screen and runs it once more.
  static Future<T> retryOnce<T>(String tripId, TravelMode mode, Future<T> Function() call, bool Function(T result) needsDates) async {
    final first = await call();
    if (!needsDates(first)) return first;
    final saved = await open(tripId, mode);
    if (saved != true) return first;
    return call();
  }
}
