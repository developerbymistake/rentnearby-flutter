import 'package:bakhli/features/friends/data/friends_api.dart';
import 'package:bakhli/features/friends/models/friend_models.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../outings/data/fake_outing_transport.dart';

void main() {
  late FakeOutingTransport t;
  late FriendsApi api;

  setUp(() {
    t = FakeOutingTransport();
    final repo = OutingRepository(transport: t, cache: OutingCache(box: MemoryOutingBox(), currentUser: () => 'me'));
    api = FriendsApi(transport: t, reads: repo);
  });

  test('send: contract body with one clientRequestId and the source', () async {
    t.when('POST', OutingPaths.friendRequests, (_) => envelope(sample('friend_request_created.json')));
    final r = await api.send('33333333-3333-4333-8333-333333333333', clientRequestId: 'ffffffff-ffff-4fff-8fff-ffffffffffff', source: FriendRequestSource.profile);
    expect(t.calls.single.body, sample('send_friend_request_body.json'));
    expect(r.valueOrNull!.requestId, 'dddddddd-dddd-4ddd-8ddd-dddddddddddd');
  });

  test('received and sent use box=received|sent and parse their rows', () async {
    t.when('GET', OutingPaths.friendRequests, (c) => OutingWire(
          status: 200,
          body: envelope({
            'items': [c.params!['box'] == 'sent' ? sample('sent_friend_request.json') : sample('received_friend_request.json')],
            'nextCursor': null,
          }),
        ));
    final received = await api.received();
    final sent = await api.sent();
    expect(t.calls.map((c) => c.params!['box']), ['received', 'sent']);
    expect(received.valueOrNull!.items.single.person.firstName, 'Aman');
    expect(sent.valueOrNull!.items.single.canCancel, isTrue);
  });

  test('friends list with a counted page, accept / decline / cancel / remove paths', () async {
    t.when('GET', OutingPaths.friends, (_) => OutingWire(status: 200, body: envelope({'items': [sample('friend_item.json')], 'count': 12, 'nextCursor': null})));
    t.when('POST', OutingPaths.acceptFriend('r1'), (_) => envelope({'state': 'accepted', 'friend': sample('person_lite.json')}));
    t.when('POST', OutingPaths.declineFriend('r1'), (_) => envelope(null));
    t.when('DELETE', OutingPaths.cancelFriend('r1'), (_) => envelope(null));
    t.when('DELETE', OutingPaths.friend('u1'), (_) => envelope(null));
    final list = await api.friends(q: '  ');
    expect(list.valueOrNull!.count, 12);
    expect(list.valueOrNull!.items.single.person.username, 'Bakhli#12345678');
    expect(t.calls.first.params, isEmpty, reason: 'a blank search sends no q');
    expect((await api.accept('r1')).valueOrNull!.friend.firstName, 'Aman');
    expect(await api.decline('r1'), isA<OutingOk<void>>());
    expect(await api.cancel('r1'), isA<OutingOk<void>>());
    expect(await api.remove('u1'), isA<OutingOk<void>>());
  });

  test('quota and the daily limit refusal', () async {
    t.when('GET', OutingPaths.friendQuota, (_) => OutingWire(status: 200, body: envelope(sample('friend_quota.json'))));
    final q = (await api.quota()).valueOrNull!;
    expect(q.dailyReached, isTrue);
    expect(q.waitingReached, isFalse);
    t.when('POST', OutingPaths.friendRequests, (c) => throw refusal(c.path, 429, 'FriendDailyLimit', sample('error_FriendDailyLimit.json')['data']));
    final r = await api.send('x', clientRequestId: 'c', source: FriendRequestSource.qr);
    expect(r.failureOrNull, isA<OutingFriendRefused>());
  });

  test('find: found person with the friend state, or nobody', () async {
    t.when('POST', OutingPaths.findFriend, (c) => envelope(c.body!['query'] == 'nobody'
        ? {'found': false}
        : {'found': true, 'person': {'person': sample('person_lite_friend.json'), 'friend': sample('friend_state_none.json')}}));
    expect((await api.find(' kabir ', source: FriendRequestSource.search)).valueOrNull!.friend.state, FriendStateKind.none);
    expect(t.calls.single.body, {'query': 'kabir', 'source': 'search'});
    expect((await api.find('nobody', source: FriendRequestSource.search)).valueOrNull, isNull);
  });
}
