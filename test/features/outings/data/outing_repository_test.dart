import 'dart:async';

import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_join_repository.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_join_models.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_requests.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_outing_transport.dart';

const _id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

void main() {
  late FakeOutingTransport t;
  late OutingCache cache;
  late OutingRepository repo;
  var now = DateTime(2026, 12, 2, 10);

  setUp(() {
    now = DateTime(2026, 12, 2, 10);
    t = FakeOutingTransport();
    cache = OutingCache(box: MemoryOutingBox(), currentUser: () => 'user-1', clock: () => now);
    repo = OutingRepository(transport: t, cache: cache);
  });

  test('200 parallel reads of one page make ONE call (single flight)', () async {
    t.gate = Completer<void>();
    t.when('GET', OutingPaths.trip(_id), (_) => OutingWire(status: 200, body: envelope(sample('outing_page_owner.json')), etag: 'W/"1"'));
    final all = [for (var i = 0; i < 200; i++) repo.page(_id)];
    t.gate!.complete();
    final results = await Future.wait(all);
    expect(t.calls.length, 1);
    expect(results.every((r) => r is OutingOk<OutingPage>), isTrue);
  });

  test('within 30 s the cached copy answers; after that a 304 keeps the cached copy', () async {
    var served = 0;
    t.when('GET', OutingPaths.trip(_id), (c) {
      served++;
      if (c.ifNoneMatch == 'W/"1"') return const OutingWire(status: 304, body: {});
      return OutingWire(status: 200, body: envelope(sample('outing_page_owner.json')), etag: 'W/"1"');
    });
    final first = await repo.page(_id);
    expect(first.valueOrNull!.card.title, 'Nainital with friends');
    await repo.page(_id);
    expect(served, 1, reason: 'fresh copy, no call');
    now = now.add(const Duration(seconds: 31));
    final again = await repo.page(_id);
    expect(served, 2);
    expect(t.calls.last.ifNoneMatch, 'W/"1"');
    expect(again.valueOrNull!.card.title, 'Nainital with friends');
    expect((await repo.cachedPage(_id))!.card.title, 'Nainital with friends');
  });

  test('a 404 evicts the cached page and maps to one not-found shape', () async {
    var gone = false;
    t.when('GET', OutingPaths.trip(_id), (c) {
      if (gone) throw refusal(c.path, 404, 'TripNotFound');
      return OutingWire(status: 200, body: envelope(sample('outing_page_owner.json')), etag: 'W/"1"');
    });
    await repo.page(_id);
    gone = true;
    final r = await repo.page(_id, force: true);
    expect(r.failureOrNull, isA<OutingNotFound>());
    expect(await repo.cachedPage(_id), isNull);
  });

  test('create retries the same clientTripId and lists are revalidated after it', () async {
    t.when('POST', OutingPaths.trips, (_) => envelope(sample('outing_page_owner.json')));
    t.when('GET', OutingPaths.mine, (_) => OutingWire(status: 200, body: envelope(sample('trips_mine.json'))));
    await repo.mine();
    final body = CreateOutingBody.plan(
      clientTripId: 'c1',
      title: 'Nainital with friends',
      about: '',
      seats: 6,
      joinGender: JoinGender.anyone,
      visibility: OutingVisibility.public,
      cityKey: 210000001,
      when: const OutingRough(months: 2),
    );
    final r = await repo.create(body);
    expect(r, isA<OutingOk<OutingPage>>());
    expect(t.calls.where((c) => c.method == 'POST').single.body!['clientTripId'], 'c1');
    await repo.mine();
    expect(t.calls.where((c) => c.path == OutingPaths.mine).length, 2, reason: 'create evicts My Trips');
  });

  test('a refusal on create maps to the limit failure with its data', () async {
    t.when('POST', OutingPaths.trips, (c) => throw refusal(c.path, 409, 'PlanLimitReached', sample('error_PlanLimitReached.json')['data']));
    final r = await repo.create(CreateOutingBody.plan(
      clientTripId: 'c2',
      title: 'x y z',
      about: '',
      seats: 2,
      joinGender: JoinGender.anyone,
      visibility: OutingVisibility.private,
      cityKey: 1,
      when: const OutingRough(months: 1),
    ));
    final f = r.failureOrNull as OutingLimitReached;
    expect(f.data.used, 4);
  });

  test('My Trips first page goes to disk per user; query keys carry tab and kind', () async {
    t.when('GET', OutingPaths.mine, (c) => OutingWire(status: 200, body: envelope(sample('trips_mine.json'))));
    await repo.mine(tab: OutingMineTab.joined, kind: OutingKind.event);
    expect(t.calls.single.params, {'tab': 'joined', 'kind': 'event'});
    expect((await repo.cachedMine(tab: OutingMineTab.joined, kind: OutingKind.event))!.items, isNotEmpty);
    expect(await repo.cachedMine(), isNull);
  });

  test('V-SUB-08: tab=requested reads my Waiting join requests as cards with myState requested', () async {
    t.when('GET', OutingPaths.mine, (c) => OutingWire(status: 200, body: envelope(sample('trips_mine_requested.json'))));
    final r = await repo.mine(tab: OutingMineTab.requested);
    expect(t.calls.single.params, {'tab': 'requested'});
    final page = r.valueOrNull!;
    expect(page.items.single.myState, OutingMyState.requested);
    expect(page.items.single.title, 'Nainital with friends');
    expect((await repo.cachedMine(tab: OutingMineTab.requested))!.items.single.myState, OutingMyState.requested);
  });

  test('join: 202 requested and 200 joined, one clientRequestId, note null', () async {
    final join = OutingJoinRepository(transport: t, reads: repo);
    t.when('POST', OutingPaths.joinRequests(_id), (_) => envelope(sample('join_result_requested.json')));
    final r = await join.send(_id, clientRequestId: 'r1');
    expect(r.valueOrNull!.state, JoinResultState.requested);
    expect(t.calls.last.body, {'clientRequestId': 'r1', 'note': null});
    t.when('POST', OutingPaths.redeemInviteLink, (_) => envelope(sample('redeem_joined.json')));
    final redeemed = await join.redeem('3f2b8c1e6a7d4e0f9b1c2d3e4f5a6b7c', clientRequestId: 'r2');
    expect(redeemed.valueOrNull!.joined, isTrue);
  });
}
