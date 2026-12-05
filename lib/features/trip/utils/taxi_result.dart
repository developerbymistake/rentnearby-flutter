import '../../buddy/shared/buddy_result.dart';

class TaxiErrorTypes {
  static const String executionDisabled = 'TripExecutionDisabled';
  static const String planLocked = 'PlanLocked';
  static const String alreadyActive = 'TaxiRequestAlreadyActive';
  static const String stateInvalid = 'TaxiRequestStateInvalid';
  static const String offerStateInvalid = 'OfferStateInvalid';
  static const String legacyActive = 'LegacyTaxiActive';
  static const String allDriversBusy = 'AllDriversBusy';
  static const String noReadyDriver = 'NoReadyDriver';
  static const String notFound = 'TaxiRequestNotFound';
  static const String overlapping = 'OverlappingTaxiRequest';
  static const String seatsTooFew = 'SeatsTooFew';
  static const String tooManyTravellers = 'TooManyTravellers';
}

class TaxiLegacyRow {
  final String id;
  final bool booked;

  const TaxiLegacyRow({required this.id, required this.booked});
}

sealed class TaxiResult<T> {
  const TaxiResult();

  T? get valueOrNull => switch (this) {
        TaxiOk<T>(:final value) => value,
        _ => null,
      };

  static TaxiResult<T> fromError<T>(Object error) {
    final String? type;
    final String? message;
    final Map<String, dynamic> data;
    final int status;
    BuddyRefused<T>? refused;
    switch (BuddyResult.fromError<T>(error)) {
      case BuddyOk<T>():
        return TaxiFailed<T>(message: error.toString());
      case BuddyOffline<T>(:final slow):
        return TaxiOffline<T>(slow: slow);
      case final BuddyFailed<T> f:
        if (f.statusCode == null) return TaxiFailed<T>(message: f.message);
        type = f.type;
        message = f.serverMessage;
        data = const {};
        status = f.statusCode!;
      case final BuddyRefused<T> r:
        refused = r;
        type = r.type;
        message = r.message;
        data = r.data;
        status = r.statusCode;
    }
    switch (type) {
      case TaxiErrorTypes.executionDisabled:
        return TaxiPaused<T>(message: message);
      case TaxiErrorTypes.planLocked:
        return TaxiPlanLocked<T>(reason: data['reason'] as String?, requestId: data['requestId'] as String?, message: message);
      case TaxiErrorTypes.alreadyActive:
        return TaxiAlreadyActive<T>(requestId: data['requestId'] as String?, message: message);
      case TaxiErrorTypes.stateInvalid:
      case TaxiErrorTypes.offerStateInvalid:
        return TaxiStateInvalid<T>(
            state: data['state'] as String?, version: (data['version'] as num?)?.toInt(), message: message);
      case TaxiErrorTypes.legacyActive:
        final rows = data['enquiries'];
        return TaxiLegacyActive<T>(
          rows: [
            if (rows is List)
              for (final r in rows)
                if (r is Map && r['id'] is String) TaxiLegacyRow(id: r['id'] as String, booked: r['booked'] == true),
          ],
          message: message,
        );
      case TaxiErrorTypes.allDriversBusy:
        return TaxiAllDriversBusy<T>(message: message);
      case TaxiErrorTypes.noReadyDriver:
        return TaxiNoReadyDriver<T>(message: message);
      case TaxiErrorTypes.notFound:
        return TaxiNotFound<T>(message: message);
      case TaxiErrorTypes.overlapping:
        return TaxiOverlap<T>(tripId: data['tripId'] as String?, tripName: data['tripName'] as String?, message: message);
    }
    final pace = refused?.retryAfterSeconds;
    return TaxiRefused<T>(
      type: type,
      statusCode: status,
      message: message,
      retryAfterSeconds: status == 429 ? (pace == null ? 1 : (pace > 120 ? 120 : pace)) : null,
      data: data,
      waitSeconds: refused?.waitSeconds,
      shortThrottle: refused?.shortThrottle ?? false,
    );
  }
}

class TaxiOk<T> extends TaxiResult<T> {
  final T value;

  const TaxiOk(this.value);
}

class TaxiPaused<T> extends TaxiResult<T> {
  final String? message;

  const TaxiPaused({this.message});
}

class TaxiPlanLocked<T> extends TaxiResult<T> {
  final String? reason;
  final String? requestId;
  final String? message;

  const TaxiPlanLocked({this.reason, this.requestId, this.message});
}

class TaxiAlreadyActive<T> extends TaxiResult<T> {
  final String? requestId;
  final String? message;

  const TaxiAlreadyActive({this.requestId, this.message});
}

class TaxiStateInvalid<T> extends TaxiResult<T> {
  final String? state;
  final int? version;
  final String? message;

  const TaxiStateInvalid({this.state, this.version, this.message});
}

class TaxiLegacyActive<T> extends TaxiResult<T> {
  final List<TaxiLegacyRow> rows;
  final String? message;

  const TaxiLegacyActive({required this.rows, this.message});
}

class TaxiAllDriversBusy<T> extends TaxiResult<T> {
  final String? message;

  const TaxiAllDriversBusy({this.message});
}

class TaxiNoReadyDriver<T> extends TaxiResult<T> {
  final String? message;

  const TaxiNoReadyDriver({this.message});
}

class TaxiOverlap<T> extends TaxiResult<T> {
  final String? tripId;
  final String? tripName;
  final String? message;

  const TaxiOverlap({this.tripId, this.tripName, this.message});
}

class TaxiNotFound<T> extends TaxiResult<T> {
  final String? message;

  const TaxiNotFound({this.message});
}

class TaxiRefused<T> extends TaxiResult<T> {
  final String? type;
  final int statusCode;
  final String? message;
  /// Retry pacing only (clamped to 120); copy uses [waitSeconds].
  final int? retryAfterSeconds;
  final Map<String, dynamic> data;
  final int? waitSeconds;
  final bool shortThrottle;

  const TaxiRefused({
    required this.type,
    required this.statusCode,
    this.message,
    this.retryAfterSeconds,
    this.data = const {},
    this.waitSeconds,
    this.shortThrottle = false,
  });

  bool get rateLimited => statusCode == 429;
}

class TaxiOffline<T> extends TaxiResult<T> {
  final bool slow;

  const TaxiOffline({this.slow = false});
}

class TaxiFailed<T> extends TaxiResult<T> {
  final String message;

  const TaxiFailed({required this.message});
}
