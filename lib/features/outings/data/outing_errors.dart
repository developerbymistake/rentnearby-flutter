import '../../buddy/shared/buddy_json.dart';
import '../../buddy/shared/buddy_result.dart';
import '../../face/face_gate_strings.dart';
import '../../friends/models/friend_models.dart';
import '../../plan_limits/item_limit_models.dart';

/// Wire error types of the frozen contract (LANES 2.2); the app table of record also lives in `social_error_types.dart`.
abstract final class OutingErrorTypes {
  static const String invalidPlan = 'InvalidPlan';
  static const String textNotAllowed = 'TextNotAllowed';
  static const String textTooLong = 'TextTooLong';
  static const String selfRequest = 'SelfRequest';
  static const String tripDatesInvalid = 'TripDatesInvalid';
  static const String tripTooLong = 'TripTooLong';
  static const String peopleInvalid = 'PeopleInvalid';
  static const String sightseeingDatesInvalid = 'SightseeingDatesInvalid';
  static const String eventTaxiShape = 'EventTaxiShape';
  static const String stayDatesOutsideTrip = 'StayDatesOutsideTrip';
  static const String seekerOnly = 'SeekerOnly';
  static const String profileRequired = 'ProfileRequired';
  static const String genderRuleRefused = 'GenderRuleRefused';
  static const String plusRequired = 'PlusRequired';
  static const String socialOnHold = 'SocialOnHold';
  static const String friendRequestsOnHold = 'FriendRequestsOnHold';
  static const String notTripOwner = 'NotTripOwner';
  static const String identityLocked = 'IdentityLocked';
  static const String tripNotFound = 'TripNotFound';
  static const String personNotFound = 'PersonNotFound';
  static const String planLimitReached = 'PlanLimitReached';
  static const String eventLimitReached = 'EventLimitReached';
  static const String rideLimitReached = 'RideLimitReached';
  static const String taxiNotForRides = 'TaxiNotForRides';
  static const String itemLockedByPlan = 'ItemLockedByPlan';
  static const String outingReadOnly = 'OutingReadOnly';
  static const String outingHidden = 'OutingHidden';
  static const String tripNotStarted = 'TripNotStarted';
  static const String tripCompleted = 'TripCompleted';
  static const String locationRequired = 'LocationRequired';
  static const String tripVersionConflict = 'TripVersionConflict';
  static const String seatsBelowJoined = 'SeatsBelowJoined';
  static const String removeMembersFirst = 'RemoveMembersFirst';
  static const String useJoinRequest = 'UseJoinRequest';
  static const String tripFull = 'TripFull';
  static const String tripRequestsFull = 'TripRequestsFull';
  static const String alreadyMember = 'AlreadyMember';
  static const String alreadyRequested = 'AlreadyRequested';
  static const String askAgainLater = 'AskAgainLater';
  static const String cannotRejoin = 'CannotRejoin';
  static const String joinClosed = 'JoinClosed';
  static const String joinRequestGone = 'JoinRequestGone';
  static const String tripGenderMismatch = 'TripGenderMismatch';
  static const String tripDatesLocked = 'TripDatesLocked';
  static const String planLocked = 'PlanLocked';
  static const String tripDatesRequired = 'TripDatesRequired';
  static const String dayInPast = 'DayInPast';
  static const String eventTooSoon = 'EventTooSoon';
  static const String stayNotForEvents = 'StayNotForEvents';
  static const String tripHasOpenBalances = 'TripHasOpenBalances';
  static const String alreadyFriends = 'AlreadyFriends';
  static const String friendWaitingLimit = 'FriendWaitingLimit';
  static const String friendResendCooldown = 'FriendResendCooldown';
  static const String friendLimit = 'FriendLimit';
  static const String cannotAddNow = 'CannotAddNow';
  static const String requestEnded = 'RequestEnded';
  static const String placeOutsideCity = 'PlaceOutsideCity';
  static const String createLimit = 'CreateLimit';
  static const String joinRequestLimit = 'JoinRequestLimit';
  static const String friendDailyLimit = 'FriendDailyLimit';
  static const String newChatLimit = 'NewChatLimit';
  static const String tooManyRequests = 'TooManyRequests';
  static const String cityCatalogUnavailable = 'CityCatalogUnavailable';
  static const String payloadTooLarge = 'PayloadTooLarge';
  static const String feedbackTooSoon = 'FeedbackTooSoon';
  static const String faceVerifyRequired = 'FaceVerifyRequired';

  /// Every type of LANES 2.2 (61), in table order, plus the weekly feedback refusal.
  static const List<String> contract = [
    invalidPlan, textNotAllowed, textTooLong, selfRequest, tripDatesInvalid, tripTooLong, peopleInvalid,
    sightseeingDatesInvalid, eventTaxiShape, stayDatesOutsideTrip,
    seekerOnly, profileRequired, genderRuleRefused, plusRequired, socialOnHold, friendRequestsOnHold, notTripOwner, identityLocked,
    tripNotFound, personNotFound,
    planLimitReached, eventLimitReached, rideLimitReached, itemLockedByPlan, outingReadOnly, outingHidden, tripNotStarted, tripCompleted, locationRequired,
    tripVersionConflict, seatsBelowJoined, removeMembersFirst, useJoinRequest, tripFull, tripRequestsFull, alreadyMember, alreadyRequested,
    askAgainLater, cannotRejoin, joinClosed, joinRequestGone, tripGenderMismatch, tripDatesLocked, planLocked, tripDatesRequired, dayInPast,
    eventTooSoon, stayNotForEvents, taxiNotForRides, tripHasOpenBalances, alreadyFriends, friendWaitingLimit, friendResendCooldown, friendLimit, cannotAddNow,
    requestEnded,
    placeOutsideCity,
    createLimit, joinRequestLimit, friendDailyLimit, newChatLimit, tooManyRequests,
    cityCatalogUnavailable,
    feedbackTooSoon,
  ];
}

/// One typed failure per error family; UI reacts by type, never by parsing a message.
sealed class OutingFailure {
  const OutingFailure({this.type, this.status = 0});

  final String? type;
  final int status;

  static final Expando<BuddyRefused<Object?>> _refusals = Expando<BuddyRefused<Object?>>();

  BuddyRefused<Object?>? get refusal => _refusals[this];

  int? get waitSeconds => refusal?.waitSeconds;

  /// Maps a non-ok result; an ok result is a programming error and maps to [OutingUnknown].
  static OutingFailure of(BuddyResult<Object?> r) => switch (r) {
        BuddyOk() => const OutingUnknown(),
        BuddyOffline(:final slow) => slow ? const OutingOffline(slow: true) : const OutingOffline(),
        BuddyFailed() => const OutingServerError(),
        final BuddyRefused<Object?> refused => _keep(
            _typed(type: refused.type, status: refused.statusCode, data: refused.data, retryAfterSeconds: refused.retryAfterSeconds),
            refused),
      };

  static OutingFailure fromRefusal({String? type, required int status, Map<String, dynamic> data = const {}, int? retryAfterSeconds}) => _keep(
        _typed(type: type, status: status, data: data, retryAfterSeconds: retryAfterSeconds),
        BuddyRefused<Object?>(type: type, statusCode: status, data: data, retryAfterSeconds: retryAfterSeconds));

  static OutingFailure _keep(OutingFailure failure, BuddyRefused<Object?> refused) {
    _refusals[failure] = refused;
    return failure;
  }

  static OutingFailure _typed({String? type, required int status, Map<String, dynamic> data = const {}, int? retryAfterSeconds}) {
    final t = type ?? (status == 413 ? OutingErrorTypes.payloadTooLarge : null);
    switch (t) {
      case OutingErrorTypes.planLimitReached:
      case OutingErrorTypes.eventLimitReached:
      case OutingErrorTypes.rideLimitReached:
        return OutingLimitReached(t!, status, LimitData.fromJson(data));
      case OutingErrorTypes.itemLockedByPlan:
        return OutingLocked(status, ItemLockedData.fromJson(data));
      case OutingErrorTypes.outingReadOnly:
      case OutingErrorTypes.outingHidden:
      case OutingErrorTypes.tripCompleted:
        return OutingReadOnlyFailure(t!, status);
      case OutingErrorTypes.plusRequired:
        return OutingPlusRequired(status, PlusRequiredData.fromJson(data));
      case OutingErrorTypes.genderRuleRefused:
      case OutingErrorTypes.tripGenderMismatch:
        return OutingGenderRefused(t!, status, joinGender: BuddyJson.str(data['joinGender']), reason: BuddyJson.strOrNull(data['reason']));
      case OutingErrorTypes.tripNotFound:
      case OutingErrorTypes.personNotFound:
        return OutingNotFound(t!, status);
      case OutingErrorTypes.invalidPlan:
      case OutingErrorTypes.textNotAllowed:
      case OutingErrorTypes.textTooLong:
        return OutingInvalidField(t!, status,
            field: BuddyJson.strOrNull(data['field']), reason: BuddyJson.strOrNull(data['reason']), max: BuddyJson.intOrNull(data['max']));
      case OutingErrorTypes.tripVersionConflict:
        return OutingVersionConflict(status, BuddyJson.intOrNull(data['version']));
      case OutingErrorTypes.seatsBelowJoined:
        return OutingSeatsBelowJoined(status, BuddyJson.integer(data['joined']));
      case OutingErrorTypes.removeMembersFirst:
        return OutingRemoveMembersFirst(status, BuddyJson.integer(data['count']));
      case OutingErrorTypes.useJoinRequest:
        return OutingUseJoinRequest(status, BuddyJson.str(data['tripId']));
      case OutingErrorTypes.tripFull:
      case OutingErrorTypes.tripRequestsFull:
      case OutingErrorTypes.alreadyMember:
      case OutingErrorTypes.alreadyRequested:
      case OutingErrorTypes.askAgainLater:
      case OutingErrorTypes.cannotRejoin:
      case OutingErrorTypes.joinClosed:
      case OutingErrorTypes.joinRequestGone:
        return OutingJoinNotOpen(t!, status, availableAt: BuddyJson.time(data['availableAt']));
      case OutingErrorTypes.joinRequestLimit:
        return OutingJoinLimit(status, JoinLimitData.fromJson(data));
      case OutingErrorTypes.newChatLimit:
        return OutingNewChatLimit(status, NewChatLimitData.fromJson(data));
      case OutingErrorTypes.alreadyFriends:
      case OutingErrorTypes.friendWaitingLimit:
      case OutingErrorTypes.friendResendCooldown:
      case OutingErrorTypes.friendLimit:
      case OutingErrorTypes.cannotAddNow:
      case OutingErrorTypes.requestEnded:
      case OutingErrorTypes.friendDailyLimit:
      case OutingErrorTypes.selfRequest:
        return OutingFriendRefused(t!, status, FriendLimitData.fromJson(data));
      case OutingErrorTypes.socialOnHold:
      case OutingErrorTypes.friendRequestsOnHold:
        return OutingOnHold(t!, status, BuddyJson.time(data['until']));
      case OutingErrorTypes.createLimit:
      case OutingErrorTypes.tooManyRequests:
      case OutingErrorTypes.feedbackTooSoon:
        return OutingRateLimited(t!, status,
            retryAfter: Duration(seconds: retryAfterSeconds ?? 1), nextAllowedAt: BuddyJson.time(data['nextAllowedAt']));
      case OutingErrorTypes.cityCatalogUnavailable:
        return OutingUnavailable(t!, status);
      case OutingErrorTypes.placeOutsideCity:
      case OutingErrorTypes.locationRequired:
        return OutingPlaceRefused(t!, status);
      case OutingErrorTypes.tripDatesInvalid:
      case OutingErrorTypes.tripTooLong:
      case OutingErrorTypes.peopleInvalid:
      case OutingErrorTypes.sightseeingDatesInvalid:
      case OutingErrorTypes.eventTaxiShape:
      case OutingErrorTypes.stayDatesOutsideTrip:
      case OutingErrorTypes.tripDatesLocked:
      case OutingErrorTypes.planLocked:
      case OutingErrorTypes.tripDatesRequired:
      case OutingErrorTypes.dayInPast:
      case OutingErrorTypes.eventTooSoon:
      case OutingErrorTypes.stayNotForEvents:
      case OutingErrorTypes.taxiNotForRides:
      case OutingErrorTypes.tripNotStarted:
      case OutingErrorTypes.tripHasOpenBalances:
        return OutingDatesRefused(t!, status,
            dateMode: BuddyJson.strOrNull(data['dateMode']), windowMonths: BuddyJson.intOrNull(data['windowMonths']));
      case OutingErrorTypes.seekerOnly:
      case OutingErrorTypes.profileRequired:
      case OutingErrorTypes.notTripOwner:
      case OutingErrorTypes.identityLocked:
        return OutingAccessRefused(t!, status);
      case OutingErrorTypes.faceVerifyRequired:
        return OutingFaceVerifyRequired(
          status,
          FaceGateState.parse(data['state']),
        );
      case OutingErrorTypes.payloadTooLarge:
        return OutingPayloadTooLarge(status);
      default:
        if (status == 429) return OutingRateLimited(OutingErrorTypes.tooManyRequests, status, retryAfter: Duration(seconds: retryAfterSeconds ?? 1));
        if (status == 404) return OutingNotFound(OutingErrorTypes.tripNotFound, status);
        return OutingUnknown(type: t, status: status);
    }
  }
}

class OutingOffline extends OutingFailure {
  const OutingOffline({this.slow = false});

  final bool slow;
}

class OutingServerError extends OutingFailure {
  const OutingServerError() : super(status: 500);
}

class OutingUnknown extends OutingFailure {
  const OutingUnknown({super.type, super.status});
}

class OutingLimitReached extends OutingFailure {
  const OutingLimitReached(String type, int status, this.data) : super(type: type, status: status);

  final LimitData data;
}

/// Owner only: the item is locked by the plan state.
class OutingLocked extends OutingFailure {
  const OutingLocked(int status, this.data) : super(type: OutingErrorTypes.itemLockedByPlan, status: status);

  final ItemLockedData data;
}

/// Everyone else on a locked, hidden or completed outing (no billing word in the UI).
class OutingReadOnlyFailure extends OutingFailure {
  const OutingReadOnlyFailure(String type, int status) : super(type: type, status: status);

  bool get hidden => type == OutingErrorTypes.outingHidden;
  bool get completed => type == OutingErrorTypes.tripCompleted;
}

class OutingPlusRequired extends OutingFailure {
  const OutingPlusRequired(int status, this.data) : super(type: OutingErrorTypes.plusRequired, status: status);

  final PlusRequiredData data;
}

class OutingGenderRefused extends OutingFailure {
  const OutingGenderRefused(String type, int status, {required this.joinGender, this.reason}) : super(type: type, status: status);

  final String joinGender;
  final String? reason;
}

/// One shape for every hidden cause (private, friends-only, blocked, hidden, deleted, bad link).
class OutingNotFound extends OutingFailure {
  const OutingNotFound(String type, int status) : super(type: type, status: status);
}

class OutingInvalidField extends OutingFailure {
  const OutingInvalidField(String type, int status, {this.field, this.reason, this.max}) : super(type: type, status: status);

  final String? field;
  final String? reason;
  final int? max;
}

class OutingVersionConflict extends OutingFailure {
  const OutingVersionConflict(int status, this.version) : super(type: OutingErrorTypes.tripVersionConflict, status: status);

  final int? version;
}

class OutingSeatsBelowJoined extends OutingFailure {
  const OutingSeatsBelowJoined(int status, this.joined) : super(type: OutingErrorTypes.seatsBelowJoined, status: status);

  final int joined;
}

class OutingRemoveMembersFirst extends OutingFailure {
  const OutingRemoveMembersFirst(int status, this.count) : super(type: OutingErrorTypes.removeMembersFirst, status: status);

  final int count;
}

class OutingUseJoinRequest extends OutingFailure {
  const OutingUseJoinRequest(int status, this.tripId) : super(type: OutingErrorTypes.useJoinRequest, status: status);

  final String tripId;
}

class OutingJoinNotOpen extends OutingFailure {
  const OutingJoinNotOpen(String type, int status, {this.availableAt}) : super(type: type, status: status);

  final DateTime? availableAt;
}

class OutingJoinLimit extends OutingFailure {
  const OutingJoinLimit(int status, this.data) : super(type: OutingErrorTypes.joinRequestLimit, status: status);

  final JoinLimitData data;
}

class OutingNewChatLimit extends OutingFailure {
  const OutingNewChatLimit(int status, this.data) : super(type: OutingErrorTypes.newChatLimit, status: status);

  final NewChatLimitData data;
}

class OutingFriendRefused extends OutingFailure {
  const OutingFriendRefused(String type, int status, this.data) : super(type: type, status: status);

  final FriendLimitData data;
}

class OutingOnHold extends OutingFailure {
  const OutingOnHold(String type, int status, this.until) : super(type: type, status: status);

  final DateTime? until;
}

class OutingRateLimited extends OutingFailure {
  const OutingRateLimited(String type, int status, {required this.retryAfter, this.nextAllowedAt}) : super(type: type, status: status);

  final Duration retryAfter;
  final DateTime? nextAllowedAt;
}

class OutingUnavailable extends OutingFailure {
  const OutingUnavailable(String type, int status) : super(type: type, status: status);
}

class OutingPlaceRefused extends OutingFailure {
  const OutingPlaceRefused(String type, int status) : super(type: type, status: status);
}

class OutingDatesRefused extends OutingFailure {
  const OutingDatesRefused(String type, int status, {this.dateMode, this.windowMonths}) : super(type: type, status: status);

  final String? dateMode;
  final int? windowMonths;
}

class OutingAccessRefused extends OutingFailure {
  const OutingAccessRefused(String type, int status) : super(type: type, status: status);
}

/// Create or join refused until the photo check is done; [state] picks the sheet, never a reason.
class OutingFaceVerifyRequired extends OutingFailure {
  const OutingFaceVerifyRequired(int status, this.state)
    : super(type: OutingErrorTypes.faceVerifyRequired, status: status);

  final FaceGateState state;
}

class OutingPayloadTooLarge extends OutingFailure {
  const OutingPayloadTooLarge(int status) : super(type: OutingErrorTypes.payloadTooLarge, status: status);
}

/// Result of a repository call: the value, or one typed failure.
sealed class OutingResult<T> {
  const OutingResult();

  static OutingResult<T> from<T>(BuddyResult<T> r) => switch (r) {
        BuddyOk<T>(:final value) => OutingOk<T>(value),
        _ => OutingErr<T>(OutingFailure.of(r)),
      };

  T? get valueOrNull => switch (this) {
        OutingOk<T>(:final value) => value,
        OutingErr<T>() => null,
      };

  OutingFailure? get failureOrNull => switch (this) {
        OutingOk<T>() => null,
        OutingErr<T>(:final failure) => failure,
      };
}

class OutingOk<T> extends OutingResult<T> {
  const OutingOk(this.value);

  final T value;
}

class OutingErr<T> extends OutingResult<T> {
  const OutingErr(this.failure);

  final OutingFailure failure;
}
