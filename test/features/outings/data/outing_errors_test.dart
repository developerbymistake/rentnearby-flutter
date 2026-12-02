import 'dart:io';

import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/social/shared/social_error_types.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_outing_transport.dart';

void main() {
  final files = Directory(samplesDir).listSync().whereType<File>().map((f) => f.uri.pathSegments.last).where((n) => n.startsWith('error_')).toList()..sort();

  test('the app table has exactly the 63 contract types, one sample each', () {
    expect(OutingErrorTypes.contract.length, 63);
    expect(OutingErrorTypes.contract.toSet().length, 63);
    expect(files.map((f) => f.substring(6, f.length - 5)).toSet(), OutingErrorTypes.contract.toSet());
  });

  test('every contract type is also a SocialErrorTypes constant', () {
    final source = File('lib/features/social/shared/social_error_types.dart').readAsStringSync();
    for (final t in OutingErrorTypes.contract) {
      expect(source.contains("'$t'"), isTrue, reason: t);
    }
    expect(SocialErrorTypes.itemLockedByPlan, 'ItemLockedByPlan');
  });

  test('every error sample maps to a typed failure, never to Unknown', () {
    for (final f in files) {
      final s = sample(f);
      final failure = OutingFailure.fromRefusal(type: s['type'] as String, status: s['status'] as int, data: s['data'] is Map ? Map<String, dynamic>.from(s['data'] as Map) : const {});
      expect(failure, isNot(isA<OutingUnknown>()), reason: f);
      expect(failure.type, s['type'], reason: f);
      expect(failure.status, s['status'], reason: f);
    }
  });

  test('C3-1: every error sample survives the wire: DioException -> BuddyResult.fromError -> OutingFailure.of keeps type and status', () {
    for (final f in files) {
      final s = sample(f);
      final type = s['type'] as String;
      final status = s['status'] as int;
      final failure = OutingFailure.of(BuddyResult.fromError<Object?>(refusal('/x', status, type, s['data'])));
      expect(failure, isNot(isA<OutingUnknown>()), reason: f);
      expect(failure, isNot(isA<OutingServerError>()), reason: f);
      expect(failure.type, type, reason: f);
      expect(failure.status, status, reason: f);
    }
    expect(OutingFailure.of(BuddyResult.fromError<Object?>(refusal('/x', 503, 'CityCatalogUnavailable'))), isA<OutingUnavailable>());
    expect(OutingFailure.of(BuddyResult.fromError<Object?>(refusal('/x', 503, 'PlaceSearchUnavailable'))), isA<OutingUnavailable>());
  });

  test('C3-1: a bare 5xx and the catch-all InternalServerError stay a server error', () {
    DioException bare(int status, Object? data) => DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.badResponse,
          response: Response<dynamic>(requestOptions: RequestOptions(path: '/x'), statusCode: status, data: data),
        );
    expect(BuddyResult.fromError<Object?>(bare(500, {'success': false})), isA<BuddyFailed<Object?>>());
    expect(BuddyResult.fromError<Object?>(bare(502, '<html>bad gateway</html>')), isA<BuddyFailed<Object?>>());
    expect(BuddyResult.fromError<Object?>(refusal('/x', 500, BuddyResult.genericServerErrorType)), isA<BuddyFailed<Object?>>());
    expect(OutingFailure.of(BuddyResult.fromError<Object?>(bare(503, null))), isA<OutingServerError>());
  });

  test('typed data is read from the error data', () {
    Map<String, dynamic> d(String n) => Map<String, dynamic>.from(sample('error_$n.json')['data'] as Map);
    final limit = OutingFailure.fromRefusal(type: 'PlanLimitReached', status: 409, data: d('PlanLimitReached')) as OutingLimitReached;
    expect(limit.data.kind, ItemKind.plan);
    expect(limit.data.limit, 4);
    expect(limit.data.canUpgrade, isTrue);
    final locked = OutingFailure.fromRefusal(type: 'ItemLockedByPlan', status: 409, data: d('ItemLockedByPlan')) as OutingLocked;
    expect(locked.data.lockReason, ItemLockReason.plan);
    final plus = OutingFailure.fromRefusal(type: 'PlusRequired', status: 403, data: d('PlusRequired')) as OutingPlusRequired;
    expect(plus.data.feature, 'womenOnly');
    final gender = OutingFailure.fromRefusal(type: 'GenderRuleRefused', status: 403, data: d('GenderRuleRefused')) as OutingGenderRefused;
    expect(gender.reason, 'men');
    final version = OutingFailure.fromRefusal(type: 'TripVersionConflict', status: 409, data: d('TripVersionConflict')) as OutingVersionConflict;
    expect(version.version, 4);
    final seats = OutingFailure.fromRefusal(type: 'SeatsBelowJoined', status: 409, data: d('SeatsBelowJoined')) as OutingSeatsBelowJoined;
    expect(seats.joined, 5);
    final members = OutingFailure.fromRefusal(type: 'RemoveMembersFirst', status: 409, data: d('RemoveMembersFirst')) as OutingRemoveMembersFirst;
    expect(members.count, 2);
    final ask = OutingFailure.fromRefusal(type: 'AskAgainLater', status: 409, data: d('AskAgainLater')) as OutingJoinNotOpen;
    expect(ask.availableAt, isNotNull);
    final join = OutingFailure.fromRefusal(type: 'JoinRequestLimit', status: 429, data: d('JoinRequestLimit')) as OutingJoinLimit;
    expect(join.data.max, 3);
    final friend = OutingFailure.fromRefusal(type: 'FriendDailyLimit', status: 429, data: d('FriendDailyLimit')) as OutingFriendRefused;
    expect(friend.data.max, 2);
    final hold = OutingFailure.fromRefusal(type: 'SocialOnHold', status: 403, data: d('SocialOnHold')) as OutingOnHold;
    expect(hold.until, isNotNull);
    final create = OutingFailure.fromRefusal(type: 'CreateLimit', status: 429, data: d('CreateLimit'), retryAfterSeconds: 7) as OutingRateLimited;
    expect(create.nextAllowedAt, isNotNull);
    expect(create.retryAfter, const Duration(seconds: 7));
    final dates = OutingFailure.fromRefusal(type: 'TripDatesRequired', status: 409, data: d('TripDatesRequired')) as OutingDatesRefused;
    expect(dates.windowMonths, 2);
  });

  test('read-only, hidden and completed are the non-owner family; 413, bare 429 and bare 404 map too', () {
    expect(OutingFailure.fromRefusal(type: 'OutingHidden', status: 409), isA<OutingReadOnlyFailure>().having((f) => f.hidden, 'hidden', isTrue));
    expect(OutingFailure.fromRefusal(status: 413), isA<OutingPayloadTooLarge>());
    expect(OutingFailure.fromRefusal(status: 429, retryAfterSeconds: 2), isA<OutingRateLimited>());
    expect(OutingFailure.fromRefusal(status: 404), isA<OutingNotFound>());
    expect(OutingFailure.fromRefusal(type: 'SomethingNew', status: 400), isA<OutingUnknown>());
  });
}
