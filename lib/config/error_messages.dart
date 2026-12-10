import 'package:dio/dio.dart';
import '../utils/photo_upload/photo_check.dart';

import '../features/buddy/shared/buddy_json.dart';
import '../features/buddy/shared/buddy_result.dart';
import '../features/buddy/shared/strings_shared.dart';
import '../features/outings/data/outing_errors.dart';
import '../features/outings/dates/travel_strings.dart';
import '../features/outings/models/outing_models.dart';
import '../features/outings/outing_strings.dart';
import '../features/social/a/settings/settings_strings.dart';
import '../features/trip/utils/taxi_result.dart';
import '../utils/app_toast.dart';

enum ErrorKind { offline, slow, signedOut, server, refused, unknown }

enum ErrorAction {
  general,
  create,
  delete,
  respondRequest,
  inviteLink,
  removeMember,
  reportPerson,
  reportListing,
  editProfile,
  specialPrice,
}

class AppError {
  const AppError({
    required this.kind,
    this.type,
    this.status = 0,
    this.data = const {},
    this.message,
    this.waitSeconds,
    this.shortThrottle = false,
  });

  final ErrorKind kind;
  final String? type;
  final int status;
  final Map<String, dynamic> data;
  final String? message;

  final int? waitSeconds;
  final bool shortThrottle;

  String? get scope => BuddyJson.strOrNull(data['scope']);

  bool get gone => kind == ErrorKind.refused && ErrorMessages.goneTypes.contains(type);

  bool get alreadyDone => kind == ErrorKind.refused && ErrorMessages.alreadyDoneTypes.contains(type);

  static AppError of(Object failure) => switch (failure) {
        final AppError error => error,
        final DioException error => _dio(error),
        final BuddyResult<Object?> result => _buddy(result),
        final OutingFailure outing => _outing(outing),
        final TaxiResult<Object?> result => _taxi(result),
        _ => const AppError(kind: ErrorKind.unknown),
      };

  static AppError _dio(DioException e) {
    if (e.response?.statusCode == 401 && e.requestOptions.extra['skipAuth'] != true) {
      return const AppError(kind: ErrorKind.signedOut, status: 401);
    }
    return _buddy(BuddyResult.fromError<Object?>(e));
  }

  static AppError _buddy(BuddyResult<Object?> r) => switch (r) {
        BuddyOk() => const AppError(kind: ErrorKind.unknown),
        BuddyOffline(:final slow) => AppError(kind: slow ? ErrorKind.slow : ErrorKind.offline),
        BuddyFailed(:final statusCode, :final type, :final serverMessage) => statusCode == null
            ? const AppError(kind: ErrorKind.unknown)
            : AppError(kind: ErrorKind.server, status: statusCode, type: type, message: serverMessage),
        final BuddyRefused<Object?> refused => _refused(
            type: refused.type,
            status: refused.statusCode,
            data: refused.data,
            message: refused.message,
            waitSeconds: refused.waitSeconds,
            shortThrottle: refused.shortThrottle,
          ),
      };

  static AppError _refused({
    String? type,
    required int status,
    Map<String, dynamic> data = const {},
    String? message,
    int? waitSeconds,
    bool shortThrottle = false,
  }) {
    final kind = status == 401
        ? ErrorKind.signedOut
        : status >= 500 && (type == null || type == BuddyResult.genericServerErrorType)
            ? ErrorKind.server
            : ErrorKind.refused;
    return AppError(
        kind: kind, type: type, status: status, data: data, message: message, waitSeconds: waitSeconds, shortThrottle: shortThrottle);
  }

  static AppError _outing(OutingFailure f) {
    if (f is OutingOffline) return AppError(kind: f.slow ? ErrorKind.slow : ErrorKind.offline);
    if (f is OutingServerError) return const AppError(kind: ErrorKind.server, status: 500);
    final r = f.refusal;
    return _refused(
      type: r?.type ?? f.type,
      status: r?.statusCode ?? f.status,
      data: r?.data ?? const {},
      message: r?.message,
      waitSeconds: r?.waitSeconds,
      shortThrottle: r?.shortThrottle ?? false,
    );
  }

  static AppError _taxi(TaxiResult<Object?> r) {
    AppError typed(String type, String? message, [Map<String, dynamic> data = const {}]) =>
        AppError(kind: ErrorKind.refused, type: type, status: 409, message: message, data: data);
    return switch (r) {
      TaxiOk() => const AppError(kind: ErrorKind.unknown),
      TaxiOffline(:final slow) => AppError(kind: slow ? ErrorKind.slow : ErrorKind.offline),
      TaxiFailed() => const AppError(kind: ErrorKind.unknown),
      TaxiPaused(:final message) => typed(TaxiErrorTypes.executionDisabled, message),
      TaxiPlanLocked(:final reason, :final message) => typed(TaxiErrorTypes.planLocked, message, {'reason': ?reason}),
      TaxiAlreadyActive(:final message) => typed(TaxiErrorTypes.alreadyActive, message),
      TaxiStateInvalid(:final message) => typed(TaxiErrorTypes.stateInvalid, message),
      TaxiLegacyActive(:final message) => typed(TaxiErrorTypes.legacyActive, message),
      TaxiAllDriversBusy(:final message) => typed(TaxiErrorTypes.allDriversBusy, message),
      TaxiNoReadyDriver(:final message) => typed(TaxiErrorTypes.noReadyDriver, message),
      TaxiOverlap(:final message) => typed(TaxiErrorTypes.overlapping, message),
      TaxiNotFound(:final message) => typed(TaxiErrorTypes.notFound, message),
      final TaxiRefused<Object?> refused => _refused(
          type: refused.type,
          status: refused.statusCode,
          data: refused.data,
          message: refused.message,
          waitSeconds: refused.waitSeconds,
          shortThrottle: refused.shortThrottle,
        ),
    };
  }
}

typedef _Line = String? Function(AppError e, ErrorAction action, OutingKind kind);

abstract final class ErrorMessages {
  static const String offline = 'You are offline. Check your connection.';
  static const String slow = 'The server is taking too long. Check before trying again.';
  static const String serverUnavailable = 'Server is unavailable. Try again.';
  static const String somethingWrong = BuddySharedStrings.somethingWrong;
  static const String tooManyShortly = 'Too many requests. Try again shortly.';
  static const String chatBusy = 'This chat is busy. Try again shortly.';
  static const String photoBusy = 'Photo service is busy. Try again shortly.';

  static const String completeProfile = 'Complete your profile to continue.';
  static const String turnOnLocation = 'Turn on location to continue.';
  static const String citiesUnavailable = 'Cities are unavailable right now. Try again.';
  static const String couldNotJoin = 'This person cannot join right now.';
  static const String alreadyFriends = 'You are already friends.';
  static const String friendLimit = 'Friend limit reached.';
  static const String cannotAcceptNow = 'This request cannot be accepted right now.';
  static const String requestClosed = 'This request is no longer open.';
  static const String eventTime = 'Select a time at least 15 minutes ahead and within 180 days.';
  static const String checkDetails = 'Check the highlighted details.';
  static const String checkDates = 'Check the selected dates.';
  static const String textTooLong = 'Text is too long.';
  static const String cancelBookingFirst = 'Cancel the booked taxi or stay before deleting.';
  static const String personLeft = 'This person has already left.';
  static const String acceptGuidelines = 'Accept the chat guidelines to open this chat.';
  static const String incorrectOtp = 'Incorrect OTP. Please check and try again.';
  static const String codeExpired = 'This code has expired. Request a new code.';
  static const String dateInCalendar = 'Select a date within your calendar.';
  static const String priceChanged = 'This price changed. The list is updated.';
  static const String alreadyReported = 'You have already reported this listing.';

  static const String stillCanBlock = 'You can still block this person.';
  static const String reportNotSent = 'User blocked. Report not sent: daily report limit reached.';
  static const String couldNotLoad = 'Could not load. Try again.';
  static const String couldNotLoadMore = 'Could not load more. Try again.';
  static const String couldNotLoadReasons = 'Could not load reasons. Try again.';
  static const String couldNotLoadNotifications = 'Could not load notifications. Try again.';
  static const String couldNotMarkRead = 'Could not mark as read. Try again.';
  static const String couldNotSkip = 'Could not skip this. Try again.';
  static const String couldNotSaveChoice = 'Could not save your choice. Try again.';
  static const String couldNotVerifyCode = 'Could not verify the code. Try again.';
  static const String paymentNotCompleted = 'Payment was not completed. Try again.';
  static const String subscriptionEnded = 'This subscription has ended.';
  static const String planUnavailable = 'This plan is no longer available.';
  static const String chatReadOnly = 'This chat is read-only right now.';

  static String couldNotInvite(String name) => 'Could not invite $name.';

  static String publicNoInviteLink(OutingKind k) => 'Public ${OutingStrings.word(k)}s have no invite link. People send a request to join.';

  static String alreadyCreated(OutingKind k) =>
      'This ${OutingStrings.word(k)} was already created. Check ${switch (k) { OutingKind.plan => OutingStrings.tabMyTrips, OutingKind.event => OutingStrings.myEvents, OutingKind.ride => OutingStrings.myRides }}.';

  static String itemDeleted(OutingKind k) => 'This ${OutingStrings.word(k)} was deleted.';

  static const Set<String> goneTypes = {'RequestEnded', 'JoinRequestGone', 'TripNotFound', 'InviteEnded'};
  static const Set<String> alreadyDoneTypes = {'AlreadyMember', 'AlreadyFriends', 'AlreadyRequested', 'AlreadySharing', 'AlreadyRated'};
  static const Set<String> holdTypes = {'SocialOnHold', 'FriendRequestsOnHold'};

  static String waitPhrase(int? seconds) {
    if (seconds == null || seconds < 1) return 'later';
    final minutes = (seconds + 59) ~/ 60;
    if (minutes < 60) return 'after $minutes ${minutes == 1 ? 'minute' : 'minutes'}';
    final hours = (seconds + 3599) ~/ 3600;
    return 'after $hours ${hours == 1 ? 'hour' : 'hours'}';
  }

  static String limitLine(int? seconds) => 'Limit reached. Try again ${waitPhrase(seconds)}.';

  static bool isLimit(Object failure) {
    final e = AppError.of(failure);
    if (e.kind != ErrorKind.refused) return false;
    if (e.type == 'JoinRequestLimit' && e.waitSeconds == null) return false;
    return e.status == 429 || holdTypes.contains(e.type) || ((e.status == 403 || e.status == 409) && e.waitSeconds != null);
  }

  static String? _limit(AppError e, ErrorAction a, OutingKind k) => limitLine(e.waitSeconds);

  static final Map<String, _Line> table = {
    'SocialOnHold': _limit,
    'FriendRequestsOnHold': _limit,
    'CreateLimit': _limit,
    'NewChatLimit': _limit,
    'FriendDailyLimit': _limit,
    'FeedbackTooSoon': (e, a, k) => SettingsStrings.feedbackTooSoon(BuddyJson.time(e.data['nextAllowedAt'])),
    'FriendResendCooldown': _limit,
    'RateLimited': _limit,
    'TaxiRequestLimitReached': _limit,
    'OtpResendCooldown': _limit,
    'EnquiryLimitReached': _limit,
    'AskAgainLater': (e, a, k) => e.waitSeconds == null ? null : limitLine(e.waitSeconds),
    'TooManyRequests': (e, a, k) {
      final scope = e.scope?.toLowerCase();
      if (scope != null && scope.contains('room')) return chatBusy;
      if (e.waitSeconds != null) return limitLine(e.waitSeconds);
      if (scope != null && RegExp('day|daily|hour|cap').hasMatch(scope)) return limitLine(null);
      return e.shortThrottle || scope != null ? tooManyShortly : limitLine(null);
    },
    'ProfileRequired': (e, a, k) => completeProfile,
    'LocationRequired': (e, a, k) => turnOnLocation,
    'CityCatalogUnavailable': (e, a, k) => citiesUnavailable,
    'TripCitiesUnavailable': (e, a, k) => citiesUnavailable,
    'CouldNotAdd': (e, a, k) => couldNotJoin,
    'UseJoinRequest': (e, a, k) => a == ErrorAction.inviteLink ? publicNoInviteLink(k) : null,
    'AlreadyMember': (e, a, k) => 'You are already part of this ${OutingStrings.word(k)}.',
    'AlreadyFriends': (e, a, k) => alreadyFriends,
    'FriendLimit': (e, a, k) => friendLimit,
    'CannotAddNow': (e, a, k) => a == ErrorAction.respondRequest ? cannotAcceptNow : null,
    'RequestEnded': (e, a, k) => requestClosed,
    'JoinRequestGone': (e, a, k) => requestClosed,
    'TripNotFound': (e, a, k) => switch (a) {
          ErrorAction.create => itemDeleted(k),
          ErrorAction.respondRequest => requestClosed,
          _ => null,
        },
    'InvalidPlan': (e, a, k) => switch (e.data['field']) {
          'clientTripId' => alreadyCreated(k),
          'eventAt' => eventTime,
          _ => checkDetails,
        },
    'TripDatesInvalid': (e, a, k) => checkDates,
    'TripTooLong': (e, a, k) => checkDates,
    'TextTooLong': (e, a, k) => textTooLong,
    'TextNotAllowed': (e, a, k) {
      final field = _field(e);
      return a == ErrorAction.editProfile && field != null ? 'Remove phone numbers, links and emoji from $field.' : null;
    },
    'InvalidProfile': (e, a, k) {
      final field = _field(e);
      return field == null ? null : 'Check your $field.';
    },
    'PlanLocked': (e, a, k) {
      if (a != ErrorAction.delete) return TravelStrings.planLocked;
      return e.data['reason'] != null && e.message != null ? e.message : cancelBookingFirst;
    },
    'TripCompleted': (e, a, k) => switch (e.data['state']) {
          'locked' => OutingStrings.lockedToast(k),
          'readOnly' => OutingStrings.readOnly(k),
          _ => '${OutingStrings.hasEnded(k)}.',
        },
    'OutingReadOnly': (e, a, k) => OutingStrings.readOnly(k),
    'OutingHidden': (e, a, k) => OutingStrings.readOnly(k),
    'NotOnTrip': (e, a, k) => a == ErrorAction.removeMember ? personLeft : null,
    'GuidelinesNotAccepted': (e, a, k) => acceptGuidelines,
    'PhotoBusy': (e, a, k) => photoBusy,
    PhotoCheck.rejectedType: (e, a, k) => PhotoCheck.rejected,
    PhotoCheck.unavailableType: (e, a, k) => PhotoCheck.unavailable,
    'InvalidOtp': (e, a, k) => e.data['reason'] == 'expired' ? codeExpired : incorrectOtp,
    'CalendarOutsideWindow': (e, a, k) => dateInCalendar,
    'StaleEdit': (e, a, k) => a == ErrorAction.specialPrice ? priceChanged : null,
  };

  static String? _field(AppError e) {
    final raw = BuddyJson.strOrNull(e.data['field']);
    if (raw == null || raw.isEmpty) return null;
    return raw.replaceAllMapped(RegExp('[A-Z]'), (m) => ' ${m[0]!.toLowerCase()}');
  }

  static String? messageFor(
    Object failure, {
    ErrorAction action = ErrorAction.general,
    OutingKind kind = OutingKind.plan,
    String? fallback,
  }) {
    final e = AppError.of(failure);
    switch (e.kind) {
      case ErrorKind.signedOut:
        return null;
      case ErrorKind.offline:
        return offline;
      case ErrorKind.slow:
        return slow;
      case ErrorKind.server:
        return serverLine(e.message);
      case ErrorKind.unknown:
        return fallback ?? somethingWrong;
      case ErrorKind.refused:
        final line = _refusedLine(e, action, kind, fallback);
        return action == ErrorAction.reportPerson && e.status == 429 ? '$line $stillCanBlock' : line;
    }
  }

  static String _refusedLine(AppError e, ErrorAction action, OutingKind kind, String? fallback) {
    if (action == ErrorAction.reportListing && e.status == 409) return alreadyReported;
    final entry = table[e.type]?.call(e, action, kind);
    if (entry != null) return entry;
    if (isLimit(e)) return limitLine(e.waitSeconds);
    final message = e.message?.trim();
    final shown = e.type != null && (e.status < 500 || e.status == 503);
    if (shown && message != null && message.isNotEmpty) return message;
    if (e.status >= 500) return serverLine(e.message);
    return fallback ?? somethingWrong;
  }

  static String serverLine(String? message) {
    final ref = message == null ? null : RegExp(r'Ref ([A-Za-z0-9]{4,12})\s*$').firstMatch(message)?.group(1);
    return ref == null ? serverUnavailable : '$serverUnavailable (Ref $ref)';
  }

  static void show(Object failure, {ErrorAction action = ErrorAction.general, OutingKind kind = OutingKind.plan, String? fallback}) {
    final line = messageFor(failure, action: action, kind: kind, fallback: fallback);
    if (line != null) AppToast.error(line);
  }
}
