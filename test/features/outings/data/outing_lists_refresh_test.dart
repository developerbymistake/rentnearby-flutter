import 'dart:async';

import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/outings/controllers/my_outings_controller.dart';
import 'package:bakhli/features/outings/data/outing_join_repository.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/models/outing_requests.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../explore/home/explore_home_kit.dart' show exploreHomeJson;
import '../page/outing_page_test_kit.dart' show cardJson, repoWith;
import 'fake_outing_transport.dart';

const _id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

CreateOutingBody _body() => CreateOutingBody.plan(
      clientTripId: 'c1',
      title: 'Nainital with friends',
      about: '',
      seats: 6,
      joinGender: JoinGender.anyone,
      visibility: OutingVisibility.public,
      cityKey: 210000001,
      when: const OutingRough(months: 2),
    );

// A write must reach every shown list without a pull.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeOutingTransport t;
  late OutingRepository repo;
  late Map<String, List<Map<String, dynamic>>> server;

  int mineCalls() => t.calls.where((c) => c.method == 'GET' && c.path == OutingPaths.mine).length;

  Future<void> flush() async {
    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  setUp(() {
    Get.testMode = true;
    Get.reset();
    t = FakeOutingTransport();
    repo = repoWith(t);
    server = {};
    t.when('GET', OutingPaths.mine, (c) => envelope({'items': [...?server[c.params?['tab']]], 'nextCursor': null}));
    t.when('POST', OutingPaths.trips, (_) => envelope(sample('outing_page_owner.json')));
    t.when('PUT', OutingPaths.trip(_id), (_) => envelope(sample('outing_page_owner.json')));
    t.when('DELETE', OutingPaths.trip(_id), (_) => envelope(<String, dynamic>{}));
    t.when('POST', OutingPaths.leave(_id), (_) => envelope(<String, dynamic>{}));
    t.when('POST', OutingPaths.joinRequests(_id), (_) => envelope(sample('join_result_requested.json')));
  });
  tearDown(Get.reset);

  Future<MyOutingsController> shown(MyOutingsTab tab) async {
    final c = Get.put(MyOutingsController(repository: repo));
    await c.ensure(tab, OutingKind.plan);
    return c;
  }

  List<String> titles(MyOutingsController c, MyOutingsTab tab) => [for (final s in c.sources(tab, OutingKind.plan)) ...s.items.map((o) => o.title)];

  test('a created plan appears in the shown list without a pull; one write asks once', () async {
    final c = await shown(MyOutingsTab.mine);
    expect(titles(c, MyOutingsTab.mine), isEmpty);
    final before = mineCalls();
    server['mine'] = [cardJson(_id, title: 'New plan')];
    await repo.create(_body());
    await flush();
    expect(titles(c, MyOutingsTab.mine), ['New plan']);
    await flush();
    expect(mineCalls(), before + 1, reason: 'no refetch loop');
  });

  test('an edit shows in the list at once', () async {
    server['mine'] = [cardJson(_id, title: 'Old title')];
    final c = await shown(MyOutingsTab.mine);
    server['mine'] = [cardJson(_id, title: 'New title')];
    await repo.update(_id, const UpdateOutingBody(version: 1, title: 'New title', about: '', seats: 6));
    await flush();
    expect(titles(c, MyOutingsTab.mine), ['New title']);
  });

  test('a deleted plan leaves before the server list answers and does not come back', () async {
    server['mine'] = [cardJson(_id, title: 'Gone soon')];
    final c = await shown(MyOutingsTab.mine);
    server['mine'] = [];
    final gate = Completer<void>();
    t.when('GET', OutingPaths.mine, (_) async {
      await gate.future;
      return envelope({'items': <Object>[], 'nextCursor': null});
    });
    await repo.delete(_id);
    expect(titles(c, MyOutingsTab.mine), isEmpty);
    await flush();
    expect(titles(c, MyOutingsTab.mine), isEmpty, reason: 'the phone snapshot is not painted again');
    gate.complete();
    await flush();
    expect(titles(c, MyOutingsTab.mine), isEmpty);
  });

  test('leaving takes it out of Joined; asking to join puts it in', () async {
    server['joined'] = [cardJson(_id, title: 'Joined one', myState: 'member')];
    final c = await shown(MyOutingsTab.joined);
    server['joined'] = [];
    await repo.leave(_id);
    await flush();
    expect(titles(c, MyOutingsTab.joined), isEmpty);
    server['requested'] = [cardJson(_id, title: 'Asked one', myState: 'requested')];
    await OutingJoinRepository(transport: t, reads: repo).send(_id, clientRequestId: 'r1');
    await flush();
    expect(titles(c, MyOutingsTab.joined), ['Asked one']);
  });

  test('a list read asked before the write is not joined or stored', () async {
    final old = Completer<void>();
    var n = 0;
    t.when('GET', OutingPaths.mine, (_) async {
      final first = n++ == 0;
      if (first) await old.future;
      return envelope({
        'items': [cardJson(_id, title: first ? 'Before' : 'After')],
        'nextCursor': null,
      });
    });
    final slow = repo.mine();
    await flush();
    await repo.create(_body());
    final fresh = await repo.mine();
    old.complete();
    await slow;
    expect(fresh.valueOrNull!.items.single.title, 'After');
    expect((await repo.mine()).valueOrNull!.items.single.title, 'After');
  });

  test('Explore asks again after a create, and once more on the next open inside the server rail age', () async {
    var now = DateTime(2026, 12, 4, 10);
    t.when('GET', OutingPaths.explore, (_) => envelope(exploreHomeJson()));
    final c = Get.put(ExploreHomeController(repository: repo, clock: () => now, userIdOf: () => 'user-1'));
    int calls() => t.calls.where((x) => x.path == OutingPaths.explore).length;

    await c.load();
    expect(calls(), 1);
    await repo.create(_body());
    await flush();
    expect(calls(), 2, reason: 'inside the 30 s gap, because of the write');

    now = now.add(ExploreHomeController.serverRailAge);
    await c.load();
    expect(calls(), 3, reason: 'the answer right after the write may hold the old rails');
    await c.load();
    expect(calls(), 3, reason: 'settled: the normal gap applies again');
  });

  test('Explore not opened yet makes no call on a write', () async {
    Get.put(ExploreHomeController(repository: repo, userIdOf: () => 'user-1'));
    await repo.create(_body());
    await flush();
    expect(t.calls.where((x) => x.path == OutingPaths.explore), isEmpty);
  });
}
