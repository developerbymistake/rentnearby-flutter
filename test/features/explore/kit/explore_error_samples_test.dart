import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _x(String name) => jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync()) as Map<String, dynamic>;

OutingFailure _map(String name) {
  final j = _x(name);
  final data = j['data'];
  return OutingFailure.fromRefusal(
    type: j['type'] as String?,
    status: j['status'] as int,
    data: data is Map ? Map<String, dynamic>.from(data) : const {},
  );
}

void main() {
  test('error_InvalidArea: 400 with the field, shown as the generic error', () {
    final f = _map('error_InvalidArea.json');
    expect(f, isA<OutingUnknown>());
    expect(f.type, 'InvalidArea');
    expect(f.status, 400);
    expect(_x('error_InvalidArea.json')['data'], {'field': 'districtId'});
  });

  test('error_InvalidPlan_field: 400 maps to the invalid field with its name', () {
    final f = _map('error_InvalidPlan_field.json');
    expect(f, isA<OutingInvalidField>());
    expect(f.type, OutingErrorTypes.invalidPlan);
    expect(f.status, 400);
    expect((f as OutingInvalidField).field, 'cityKey');
  });

  test('error_LocationRequired: 409 keeps its type for the Happening location block', () {
    final f = _map('error_LocationRequired.json');
    expect(f, isA<OutingPlaceRefused>());
    expect(f.type, OutingErrorTypes.locationRequired);
    expect(f.status, 409);
  });

  test('error_TooManyRequests: 429 maps to the rate limit with a retry time', () {
    final f = _map('error_TooManyRequests.json');
    expect(f, isA<OutingRateLimited>());
    expect(f.type, OutingErrorTypes.tooManyRequests);
    expect(f.status, 429);
    expect((f as OutingRateLimited).retryAfter, const Duration(seconds: 1));
  });
}
