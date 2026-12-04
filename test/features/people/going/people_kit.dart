import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';

import '../../outings/data/fake_outing_transport.dart';
import '../../plan_limits/plan_limits_kit.dart';

export '../../outings/data/fake_outing_transport.dart';
export '../../plan_limits/plan_limits_kit.dart' show FakeMe, settle, RecordingActions, installMe, pumpAt;

/// Byte copies of `build/contract_samples/explore` kept by the kit lane.
Map<String, dynamic> x(String name) => jsonDecode(File('test/features/explore/kit/samples/$name').readAsStringSync()) as Map<String, dynamic>;

OutingRepository repoWith(FakeOutingTransport t) =>
    OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1', clock: () => DateTime(2026, 12, 2, 10)));

/// `/social/me.limits` with the people switches.
SeekerItemLimits peopleLimits({bool peopleSearch = false, bool nearMe = false}) => SeekerItemLimits(
      plans: KindLimit.zero,
      events: KindLimit.zero,
      joinRequests: KindLimit.zero,
      planStateWire: peopleSearch || nearMe ? 'Plus' : 'Free',
      peopleSearch: peopleSearch,
      nearMe: nearMe,
      canUpgrade: !(peopleSearch || nearMe),
    );

FakeMe meWith(SeekerItemLimits l) => FakeMe(l);

/// A page of `n` people going (ids from p + [offset]) with [locked] counted people; [next] = cursor.
Map<String, dynamic> goingPage(int n, {int locked = 0, int offset = 0, String? next}) {
  final base = (x('people_going_free.json')['items'] as List).first as Map<String, dynamic>;
  return {
    'items': [
      for (var i = offset; i < offset + n; i++) {...base, 'userId': 'p$i', 'name': 'Person$i Test', 'initial': 'P'},
    ],
    'lockedCount': locked,
    'nextCursor': next,
  };
}

/// What the server answers a free viewer: 2 open people of the sample, 6 locked, no cursor.
Map<String, dynamic> freePage() => {
      'items': (x('people_going_free.json')['items'] as List).take(2).toList(),
      'lockedCount': 6,
      'nextCursor': null,
    };

/// 45 people in three pages: no cursor, then `c2`, then `c3`.
Map<String, dynamic> walkPage(Object? cursor, Map<String, dynamic> Function(int n, {int offset, String? next}) page) => switch (cursor) {
      null => page(20, offset: 0, next: 'c2'),
      'c2' => page(20, offset: 20, next: 'c3'),
      _ => page(5, offset: 40),
    };

/// A near page of `n` people (ids from `n` + offset), [next] = cursor.
Map<String, dynamic> nearPage(int n, {int offset = 0, String? next}) {
  final base = (x('people_near_page.json')['items'] as List).first as Map<String, dynamic>;
  return {
    'items': [
      for (var i = offset; i < offset + n; i++) {...base, 'userId': 'n$i', 'name': 'Near$i Test', 'initial': 'N'},
    ],
    'nextCursor': next,
  };
}

PersonCard person(String id, {String name = 'Aman Rawat'}) =>
    PersonCard.fromJson({...x('person_card.json'), 'userId': id, 'name': name});
