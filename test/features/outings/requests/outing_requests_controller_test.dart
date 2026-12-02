import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/requests/outing_requests_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'requests_test_kit.dart';

void main() {
  late RequestsKit kit;
  late OutingRequestsController c;

  setUp(() {
    kit = RequestsKit();
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => envelope({
          'items': [requestRow('r1', 'Aman'), requestRow('r2', 'Riya')],
          'nextCursor': 'c2',
        }));
    c = OutingRequestsController(tripId: tripId, repo: kit.join);
  });

  tearDown(Get.reset);

  test('nothing loads until the sheet starts it (no fetch on init)', () async {
    c.onInit();
    await Future<void>.delayed(Duration.zero);
    expect(kit.t.calls, isEmpty);
    c.start();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.state.value, RequestsLoad.ready);
    expect(c.waiting, 2);
    expect(c.hasMore, isTrue);
  });

  test('accept collapses the row at once and drops it on success', () async {
    await c.load();
    kit.t.gate = null;
    kit.t.when('POST', OutingPaths.acceptJoin('r1'), (_) => envelope(null));
    final f = c.accept(c.items.first);
    expect(c.waiting, 1, reason: 'optimistic');
    expect(await f, isA<RequestDone>());
    expect(c.items.map((i) => i.requestId), ['r2']);
  });

  test('a refusal puts the row back in its place (rollback)', () async {
    await c.load();
    kit.t.when('POST', OutingPaths.acceptJoin('r1'), (p) => throw refusal(p.path, 409, 'TripFull'));
    final r = await c.accept(c.items.first);
    expect(r, isA<RequestKept>());
    expect((r! as RequestKept).failure, isA<OutingJoinNotOpen>());
    expect(c.visible.map((i) => i.requestId), ['r1', 'r2']);
  });

  test('a request that ended elsewhere stays out', () async {
    await c.load();
    kit.t.when('POST', OutingPaths.declineJoin('r2'), (p) => throw refusal(p.path, 409, 'JoinRequestGone'));
    expect(await c.decline(c.items.last), isA<RequestGone>());
    expect(c.items.map((i) => i.requestId), ['r1']);
  });

  test('a second tap on a busy row does nothing', () async {
    await c.load();
    kit.t.when('POST', OutingPaths.acceptJoin('r1'), (_) => envelope(null));
    final first = c.accept(c.items.first);
    expect(await c.accept(c.items.first), isNull);
    await first;
    expect(kit.callsTo('POST', OutingPaths.acceptJoin('r1')).length, 1);
  });

  test('a 404 list is the gone state', () async {
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (p) => throw refusal(p.path, 404, 'TripNotFound'));
    await c.load();
    expect(c.state.value, RequestsLoad.gone);
  });
}
