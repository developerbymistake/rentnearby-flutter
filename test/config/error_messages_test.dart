import 'dart:convert';
import 'dart:io';

import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/trip/utils/taxi_result.dart';
import 'package:bakhli/utils/dio_error_mapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = 'test/contract_samples/errors';

DioException _refusal(int status, String? type, {Map<String, dynamic>? data, String? message = 'Server line', String? retryAfter, Object? body}) {
  final request = RequestOptions(path: '/x');
  return DioException(
    requestOptions: request,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: request,
      statusCode: status,
      headers: Headers.fromMap({if (retryAfter != null) 'retry-after': [retryAfter]}),
      data: body ?? {'error': {'type': ?type, 'message': ?message}, 'data': ?data},
    ),
  );
}

DioException _transport(DioExceptionType type) => DioException(requestOptions: RequestOptions(path: '/x'), type: type);

void main() {
  group('wait formatter', () {
    test('later, minutes under an hour, hours rounded up', () {
      expect(ErrorMessages.limitLine(null), 'Limit reached. Try again later.');
      expect(ErrorMessages.limitLine(0), 'Limit reached. Try again later.');
      expect(ErrorMessages.limitLine(1), 'Limit reached. Try again after 1 minute.');
      expect(ErrorMessages.limitLine(1500), 'Limit reached. Try again after 25 minutes.');
      expect(ErrorMessages.limitLine(3540), 'Limit reached. Try again after 59 minutes.');
      expect(ErrorMessages.limitLine(3541), 'Limit reached. Try again after 1 hour.');
      expect(ErrorMessages.limitLine(3600), 'Limit reached. Try again after 1 hour.');
      expect(ErrorMessages.limitLine(3601), 'Limit reached. Try again after 2 hours.');
      expect(ErrorMessages.limitLine(72 * 3600), 'Limit reached. Try again after 72 hours.');
    });

    test('the body wait beats the header; the 2 s stamp is not a wait', () {
      final both = BuddyResult.fromError<void>(_refusal(429, 'TooManyRequests', data: {'retryAfterSeconds': 7200}, retryAfter: '9'))
          as BuddyRefused<void>;
      expect((both.waitSeconds, both.retryAfterSeconds), (7200, 9));
      final stamp = BuddyResult.fromError<void>(_refusal(429, 'TooManyRequests', retryAfter: '2')) as BuddyRefused<void>;
      expect((stamp.waitSeconds, stamp.retryAfterSeconds, stamp.shortThrottle), (null, 2, true));
      final none = BuddyResult.fromError<void>(_refusal(429, 'TooManyRequests')) as BuddyRefused<void>;
      expect((none.waitSeconds, none.retryAfterSeconds, none.shortThrottle), (null, 1, false));
      expect(both.cast<int>().waitSeconds, 7200);
    });

    test('OutingFailure and TaxiResult keep the unclamped wait; no date is turned into a wait', () {
      final outing = OutingFailure.of(BuddyResult.fromError<Object?>(
          _refusal(403, 'SocialOnHold', data: {'until': '2030-01-01T00:00:00Z', 'retryAfterSeconds': 7200})));
      expect(outing.waitSeconds, 7200);
      final dated = OutingFailure.fromRefusal(type: 'SocialOnHold', status: 403, data: {'until': '2030-01-01T00:00:00Z'});
      expect(ErrorMessages.messageFor(dated), 'Limit reached. Try again later.');
      final taxi = TaxiResult.fromError<void>(_refusal(429, 'TaxiRequestLimitReached', retryAfter: '3000')) as TaxiRefused<void>;
      expect((taxi.retryAfterSeconds, taxi.waitSeconds), (120, 3000));
      expect(ErrorMessages.messageFor(taxi), 'Limit reached. Try again after 50 minutes.');
    });
  });

  group('transport', () {
    test('offline, slow, signed out, server', () {
      expect(ErrorMessages.messageFor(_transport(DioExceptionType.connectionError)), ErrorMessages.offline);
      expect(ErrorMessages.messageFor(_transport(DioExceptionType.receiveTimeout)), ErrorMessages.slow);
      expect(ErrorMessages.messageFor(OutingFailure.of(BuddyResult.fromError<Object?>(_transport(DioExceptionType.sendTimeout)))),
          ErrorMessages.slow);
      expect((TaxiResult.fromError<void>(_transport(DioExceptionType.receiveTimeout)) as TaxiOffline<void>).slow, isTrue);
      expect(ErrorMessages.messageFor(_refusal(401, null)), isNull);
      expect(ErrorMessages.messageFor(_refusal(500, null, body: '<html></html>')), ErrorMessages.serverUnavailable);
      expect(ErrorMessages.messageFor(_refusal(500, 'InternalServerError', message: 'Failed. Ref abcd1234')),
          '${ErrorMessages.serverUnavailable} (Ref abcd1234)');
    });

    test('the Dio mapper: silent 401, slow line, limit line, typed 503, non-envelope body', () {
      expect(DioErrorMapper.toMessage(_refusal(401, null), 'x'), '');
      expect(DioErrorMapper.toMessage(_transport(DioExceptionType.receiveTimeout), 'x'), ErrorMessages.slow);
      expect(DioErrorMapper.toMessage(_refusal(429, 'TooManyRequests', retryAfter: '90'), 'x'), 'Limit reached. Try again after 2 minutes.');
      expect(DioErrorMapper.toMessage(_refusal(403, 'SocialOnHold', data: {'retryAfterSeconds': 7200}), 'x'),
          'Limit reached. Try again after 2 hours.');
      expect(DioErrorMapper.toMessage(_refusal(503, 'GatewayError', message: 'Payment is busy.'), 'x'), 'Payment is busy.');
      expect(DioErrorMapper.toMessage(_refusal(409, null, body: {'error': 'oops'}), 'x'), 'x');
      expect(DioErrorMapper.errorType(_refusal(409, null, body: <String, dynamic>{'error': {'type': 5}})), isNull);
    });
  });

  group('messageFor', () {
    test('TooManyRequests: room, daily cap, short throttle', () {
      expect(ErrorMessages.messageFor(_refusal(429, 'TooManyRequests', data: {'scope': 'room', 'retryAfterSeconds': 5})),
          ErrorMessages.chatBusy);
      expect(ErrorMessages.messageFor(_refusal(429, 'TooManyRequests', data: {'scope': 'daily'}, retryAfter: '2')),
          'Limit reached. Try again later.');
      expect(ErrorMessages.messageFor(_refusal(429, 'TooManyRequests', retryAfter: '2')), ErrorMessages.tooManyShortly);
    });

    test('the additive fields may be absent', () {
      expect(ErrorMessages.messageFor(_refusal(409, 'TripCompleted')), 'This plan has ended.');
      expect(ErrorMessages.messageFor(_refusal(409, 'TripCompleted', data: {'state': 'locked'})), 'This plan is locked.');
      expect(ErrorMessages.messageFor(_refusal(400, 'InvalidOtp')), ErrorMessages.incorrectOtp);
      expect(ErrorMessages.messageFor(_refusal(400, 'InvalidOtp', data: {'reason': 'expired'})), ErrorMessages.codeExpired);
      expect(ErrorMessages.messageFor(_refusal(409, 'AskAgainLater', message: 'You can ask again later.')), 'You can ask again later.');
    });

    test('the open join request cap has no wait: its own server line stays', () {
      expect(ErrorMessages.messageFor(_refusal(429, 'JoinRequestLimit', message: 'You have reached your open join requests.')),
          'You have reached your open join requests.');
    });

    test('actions, gone and already done', () {
      final ended = AppError.of(_refusal(409, 'RequestEnded'));
      expect((ended.gone, ended.alreadyDone), (true, false));
      expect(AppError.of(_refusal(409, 'AlreadyMember')).alreadyDone, isTrue);
      expect(ErrorMessages.messageFor(_refusal(404, 'TripNotFound'), action: ErrorAction.respondRequest), ErrorMessages.requestClosed);
      expect(ErrorMessages.messageFor(_refusal(400, 'InvalidPlan', data: {'field': 'clientTripId'}), action: ErrorAction.create),
          ErrorMessages.alreadyCreated(OutingKind.plan));
      expect(ErrorMessages.messageFor(_refusal(404, 'TripNotFound'), action: ErrorAction.create, kind: OutingKind.event),
          ErrorMessages.itemDeleted(OutingKind.event));
      expect(ErrorMessages.messageFor(_refusal(409, 'UseJoinRequest'), action: ErrorAction.inviteLink, kind: OutingKind.event),
          'Public events have no invite link. People send a request to join.');
      expect(ErrorMessages.messageFor(_refusal(429, 'TooManyRequests', retryAfter: '3600'), action: ErrorAction.reportPerson),
          'Limit reached. Try again after 1 hour. ${ErrorMessages.stillCanBlock}');
      expect(ErrorMessages.messageFor(_refusal(404, 'PersonNotFound', message: 'No one found.')), 'No one found.');
      expect(ErrorMessages.messageFor(_refusal(409, null, message: null), fallback: 'Could not send.'), 'Could not send.');
    });
  });

  group('contract manifest', () {
    final rows = (jsonDecode(File('$_dir/error_types.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
    final ok = (jsonDecode(File('$_dir/server_message_ok.json').readAsStringSync()) as Map<String, dynamic>)
        .map((reason, types) => MapEntry(reason, (types as List).cast<String>()));
    final types = {for (final r in rows) r['type'] as String: r};

    test('every type has a table entry or a written reason, and only one of the two', () {
      final listed = {for (final group in ok.values) ...group};
      expect(ok.keys.where((reason) => reason.trim().isEmpty), isEmpty);
      expect(types.keys.where((t) => !ErrorMessages.table.containsKey(t) && !listed.contains(t)), isEmpty);
      expect(listed.where(ErrorMessages.table.containsKey), isEmpty);
      expect(listed.where((t) => !types.containsKey(t)), isEmpty);
      expect(ErrorMessages.table.keys.where((t) => !types.containsKey(t)), isEmpty);
    });

    test('a time-bound type carries retryAfterSeconds and shows the stated wait', () {
      const timeBound = [
        'SocialOnHold', 'FriendRequestsOnHold', 'CreateLimit', 'TooManyRequests', 'NewChatLimit', 'FriendDailyLimit',
        'FriendResendCooldown', 'FriendWaitingLimit', 'AskAgainLater', 'RateLimited', 'OtpResendCooldown', 'EnquiryLimitReached',
        'NameChangeTooSoon', 'RoleRequestCooldown',
      ];
      for (final t in timeBound) {
        expect(types[t]?['dataKeys'], contains('retryAfterSeconds'), reason: t);
        final status = types[t]!['status'] as int? ?? 429;
        expect(ErrorMessages.messageFor(_refusal(status, t, data: {'retryAfterSeconds': 7200})), 'Limit reached. Try again after 2 hours.',
            reason: t);
      }
    });

    test('no table entry ends in the generic line', () {
      for (final t in ErrorMessages.table.keys) {
        final status = types[t]!['status'] as int? ?? 409;
        final line = ErrorMessages.messageFor(_refusal(status, t));
        expect(line, isNot(ErrorMessages.somethingWrong), reason: t);
        expect(line, isNotNull, reason: t);
      }
    });
  });
}
