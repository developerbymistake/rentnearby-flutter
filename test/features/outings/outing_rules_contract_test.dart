import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/outings/outing_rules.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _s(String n) => jsonDecode(File('test/contract_samples/outings/$n').readAsStringSync()) as Map<String, dynamic>;

void main() {
  test('OutingRules mirrors outing_rules.json exactly', () {
    final j = _s('outing_rules.json');
    final dart = <String, Object>{
      'seatsMin': OutingRules.seatsMin,
      'seatsMax': OutingRules.seatsMax,
      'titleMin': OutingRules.titleMin,
      'titleMax': OutingRules.titleMax,
      'aboutMax': OutingRules.aboutMax,
      'noteMax': OutingRules.noteMax,
      'maxNights': OutingRules.maxNights,
      'windowMonthsMin': OutingRules.windowMonthsMin,
      'windowMonthsMax': OutingRules.windowMonthsMax,
      'windowMonthsDefault': OutingRules.windowMonthsDefault,
      'exactStartAheadDays': OutingRules.exactStartAheadDays,
      'eventMinLeadMinutes': OutingRules.eventMinLeadMinutes,
      'eventAheadDays': OutingRules.eventAheadDays,
      'maxPlaces': OutingRules.maxPlaces,
      'partyMax': OutingRules.partyMax,
      'adultsMin': OutingRules.adultsMin,
      'pendingRequestsMax': OutingRules.pendingRequestsMax,
      'createsPerDay': OutingRules.createsPerDay,
      'inviteLinkDays': OutingRules.inviteLinkDays,
      'invitesPerDay': OutingRules.invitesPerDay,
      'chatAfterEndHours': OutingRules.chatAfterEndHours,
      'eventCityChangeHours': OutingRules.eventCityChangeHours,
      'profileViewKeepDays': OutingRules.profileViewKeepDays,
      'plansNearKm': OutingRules.plansNearKm,
      'eventsNearKm': OutingRules.eventsNearKm,
      'goingPreviewMax': OutingRules.goingPreviewMax,
      'pageMax': OutingRules.pageMax,
      'feedbackMin': OutingRules.feedbackMin,
      'feedbackMax': OutingRules.feedbackMax,
      'feedbackEveryDays': OutingRules.feedbackEveryDays,
      'maxFriends': OutingRules.maxFriends,
      'maxWaitingSent': OutingRules.maxWaitingSent,
      'maxPendingReceived': OutingRules.maxPendingReceived,
      'meetNameMin': OutingRules.meetNameMin,
      'meetNameMax': OutingRules.meetNameMax,
      'meetLandmarkMin': OutingRules.meetLandmarkMin,
      'meetLandmarkMax': OutingRules.meetLandmarkMax,
      'kinds': OutingRules.kinds,
      'visibilities': OutingRules.visibilities,
      'joinGenders': OutingRules.joinGenders,
      'dateModes': OutingRules.dateModes,
      'messagePolicies': OutingRules.messagePolicies,
      'liveScopes': OutingRules.liveScopes,
      'plusFeatures': OutingRules.plusFeatures,
    };
    for (final e in dart.entries) {
      expect(j[e.key], e.value, reason: e.key);
    }
    final numeric = j.entries.where((e) => e.value is num).map((e) => e.key).toSet();
    expect(numeric.difference(dart.keys.toSet()), isEmpty, reason: 'a new server limit needs a mirror');
  });

  test('the create gender table: 3 genders x 3 choices x Plus', () {
    for (final row in (_s('gender_rule_table.json')['create'] as List).cast<Map<String, dynamic>>()) {
      final r = OutingRules.genderRule(creatorGender: row['creatorGender'] as String, joinGender: row['joinGender'] as String, hasPlus: row['hasPlus'] as bool);
      expect(r.isAllowed, row['allowed'], reason: '$row');
      if (row['allowed'] == false) {
        expect(r.errorType, row['errorType'], reason: '$row');
        if (row['reason'] != null) expect(r.reason, row['reason'], reason: '$row');
      }
    }
  });

  test('the join gender table', () {
    for (final row in (_s('gender_rule_table.json')['join'] as List).cast<Map<String, dynamic>>()) {
      expect(
        OutingRules.canJoinByGender(joinGender: row['joinGender'] as String, viewerGender: row['viewerGender'] as String, underReview: row['underReview'] as bool),
        row['canJoin'],
        reason: '$row',
      );
    }
  });

  test('dates, event time and party rules', () {
    final today = DateTime(2026, 12, 2, 9);
    expect(OutingRules.isValidExactRange(DateTime(2026, 12, 12), DateTime(2026, 12, 17), today), isTrue);
    expect(OutingRules.isValidExactRange(DateTime(2026, 12, 12), DateTime(2026, 12, 18), today), isFalse, reason: '6 nights');
    expect(OutingRules.isValidExactRange(DateTime(2026, 12, 1), DateTime(2026, 12, 2), today), isFalse, reason: 'start in the past');
    expect(OutingRules.lastEndFor(DateTime(2026, 12, 12)), DateTime(2026, 12, 17));
    expect(OutingRules.isValidEventAt(today.add(const Duration(minutes: 14)), today), isFalse);
    expect(OutingRules.isValidEventAt(today.add(const Duration(minutes: 15)), today), isTrue);
    expect(OutingRules.isValidEventAt(today.add(const Duration(days: 181)), today), isFalse);
    expect(OutingRules.isValidParty(1, 11), isTrue);
    expect(OutingRules.isValidParty(1, 12), isFalse);
    expect(OutingRules.isValidParty(0, 2), isFalse);
    expect(OutingRules.isValidTitle('  ab '), isFalse);
    expect(OutingRules.isValidSeats(51), isFalse);
  });
}
