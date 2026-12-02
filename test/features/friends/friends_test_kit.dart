import 'package:bakhli/features/friends/data/friends_api.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:get/get.dart';

import '../outings/data/fake_outing_transport.dart';
import '../social/shared/social_test_support.dart';

/// Friends calls answered by a [FakeOutingTransport] (FriendsApi.instance is swapped for the test).
FakeOutingTransport installFriends() {
  final t = FakeOutingTransport();
  final repo = OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'me'));
  FriendsApi.instance = FriendsApi(transport: t, reads: repo);
  return t;
}

OutingWire page(List<Map<String, dynamic>> items, {int? count, String? next}) =>
    OutingWire(status: 200, body: envelope({'items': items, 'count': ?count, 'nextCursor': next}));

Map<String, dynamic> person(String id, String name, {int age = 26, String? city = 'Delhi', bool plus = false}) => {
      ...sample('person_lite.json'),
      'userId': id,
      'name': name,
      'initial': name.substring(0, 1),
      'photoUrl': null,
      'age': age,
      'homeCity': city,
      'plus': plus,
    };

Map<String, dynamic> received(String requestId, String id, String name) => {'requestId': requestId, 'person': person(id, name), 'createdAt': '2026-12-02T06:15:00Z'};

Map<String, dynamic> sent(String requestId, String id, String name, {DateTime? at}) => {
      'requestId': requestId,
      'person': person(id, name),
      'state': 'waiting',
      'createdAt': (at ?? DateTime.now().toUtc().subtract(const Duration(hours: 3))).toIso8601String(),
      'canCancel': true,
    };

Map<String, dynamic> friend(String id, String name) => {'person': person(id, name), 'since': '2026-11-20T09:00:00Z'};

/// `/social/me` in the contract shape ([sample] social_me.json) with the parts a test changes.
Map<String, dynamic> meJson({
  bool isPlus = false,
  bool showBadge = false,
  int profileViews = 2,
  int friends = 12,
  int friendRequests = 2,
  String about = 'Weekend trekker.',
  List<String> skills = const ['Driver', 'Cook'],
  String? homeCity = 'Haldwani',
  bool isPrivate = false,
  String policy = 'Everyone',
  bool travelMode = false,
  bool views = false,
  bool? nearMe,
  String? planState,
  bool? canUpgrade,
  int plansUsed = 3,
  int eventsUsed = 1,
  int joinedPlans = 0,
  int joinedEvents = 0,
}) {
  final j = sample('social_me.json');
  final p = Map<String, dynamic>.from(j['profile'] as Map);
  p['about'] = about;
  p['skills'] = skills;
  p['homeCity'] = homeCity;
  p['isPrivate'] = isPrivate;
  p['messagePolicy'] = policy;
  p['photoUrl'] = null;
  final limits = Map<String, dynamic>.from(j['limits'] as Map);
  limits['travelMode'] = travelMode;
  limits['profileViews'] = views;
  limits['nearMe'] = nearMe ?? isPlus;
  if (planState != null) limits['planState'] = planState;
  if (canUpgrade != null) limits['canUpgrade'] = canUpgrade;
  limits['plans'] = {...(limits['plans'] as Map), 'used': plansUsed};
  limits['events'] = {...(limits['events'] as Map), 'used': eventsUsed};
  return {
    ...j,
    'profile': p,
    'limits': limits,
    'counts': {...(j['counts'] as Map), 'profileViews': profileViews, 'friends': friends, 'friendRequests': friendRequests, 'joinedPlans': joinedPlans, 'joinedEvents': joinedEvents},
    'plus': {'isPlus': isPlus, 'showBadge': showBadge},
  };
}

/// A signed-in Seeker with `/social/me` served by [server] and the friends calls by the returned transport.
Future<FakeOutingTransport> putMe(SocialFakeServer server, {Map<String, dynamic>? me}) async {
  server.on('GET', '/social/me', me ?? meJson());
  putSeeker();
  Get.put(SocialMeController(), permanent: true);
  final t = installFriends();
  t.when('GET', OutingPaths.friendQuota, (_) => OutingWire(status: 200, body: envelope({...sample('friend_quota.json'), 'used': 0, 'availableAt': null})));
  return t;
}
