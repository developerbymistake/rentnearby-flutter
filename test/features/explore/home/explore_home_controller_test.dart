import 'dart:async';

import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/explore/models/explore_models.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'explore_home_kit.dart';

DioException _offline() => DioException(requestOptions: RequestOptions(path: OutingPaths.explore), type: DioExceptionType.connectionError);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreRepoKit kit;
  var clock = DateTime(2026, 12, 2, 10);

  setUp(() {
    Get.testMode = true;
    Get.reset();
    kit = ExploreRepoKit();
    clock = DateTime(2026, 12, 2, 10);
  });
  tearDown(Get.reset);

  ExploreHomeController make() => ExploreHomeController(repository: kit.repo, clock: () => clock, userIdOf: () => 'user-a');

  Future<void> flush() => Future<void>.delayed(Duration.zero);

  test('registering makes no call; one request per open, a second load inside the gap makes no call', () async {
    kit.transport.when('GET', OutingPaths.explore, (_) => envelope(exploreHomeJson()));
    final c = Get.put(make());
    await flush();
    expect(kit.transport.calls, isEmpty);
    await c.load();
    await c.load();
    await c.load();
    expect(kit.transport.calls.where((x) => x.path == OutingPaths.explore).length, 1);
    expect(c.home.value!.travellers.length, 4);
    expect(c.firstLoading.value, isFalse);
    expect(kit.transport.calls.single.params, isNull);
  });

  test('two loads at once share one flight', () async {
    final gate = Completer<void>();
    kit.transport.gate = gate;
    kit.transport.when('GET', OutingPaths.explore, (_) => envelope(exploreHomeJson()));
    final c = make();
    final a = c.load();
    final b = c.load(force: true);
    gate.complete();
    await Future.wait([a, b]);
    expect(kit.transport.calls.length, 1);
  });

  test('after the 30 s gap a load asks again (ETag revalidation)', () async {
    var n = 0;
    kit.transport.when('GET', OutingPaths.explore, (c) {
      n++;
      if (c.ifNoneMatch == 'W/"x"') return const OutingWire(status: 304, body: {});
      return OutingWire(status: 200, body: envelope(exploreHomeJson()), etag: 'W/"x"');
    });
    final c = make();
    await c.load();
    clock = clock.add(ExploreHomeController.minGap + const Duration(seconds: 1));
    kit.now = kit.now.add(const Duration(seconds: 31));
    await c.load();
    expect(n, 2);
    expect(kit.transport.calls.last.ifNoneMatch, 'W/"x"');
  });

  test('an equal answer is not assigned again', () async {
    kit.transport.when('GET', OutingPaths.explore, (_) => envelope(exploreHomeJson()));
    final c = make();
    var assigned = 0;
    final w = ever(c.home, (_) => assigned++);
    await c.load();
    final first = c.home.value;
    await c.load(force: true);
    expect(identical(c.home.value, first), isTrue);
    expect(assigned, 1);
    w.dispose();
  });

  test('a changed answer is assigned', () async {
    var round = 0;
    kit.transport.when('GET', OutingPaths.explore, (_) {
      round++;
      final j = exploreHomeJson();
      if (round == 2) (j['destinations'] as List).removeLast();
      return envelope(j);
    });
    final c = make();
    await c.load();
    await c.load(force: true);
    expect(c.home.value!.destinations.length, 1);
  });

  test('force (pull-to-refresh) skips the gap and the fresh cache', () async {
    kit.transport.when('GET', OutingPaths.explore, (_) => envelope(exploreHomeJson()));
    final c = make();
    await c.load();
    await c.reload();
    expect(kit.transport.calls.length, 2);
  });

  test('connection error with nothing shown = offline (E-S3), not failed', () async {
    kit.transport.when('GET', OutingPaths.explore, (_) => throw _offline());
    final c = make();
    await c.load();
    expect(c.offline.value, isTrue);
    expect(c.failed.value, isFalse);
    expect(c.firstLoading.value, isFalse);
    expect(c.home.value, isNull);
  });

  test('server error with nothing shown = failed (E-S4), not offline', () async {
    kit.transport.when('GET', OutingPaths.explore, (_) => throw refusal(OutingPaths.explore, 500, 'ServerError'));
    final c = make();
    await c.load();
    expect(c.failed.value, isTrue);
    expect(c.offline.value, isFalse);
  });

  test('a failed reload keeps the shown data and raises no error flag', () async {
    var fail = false;
    kit.transport.when('GET', OutingPaths.explore, (_) {
      if (fail) throw _offline();
      return envelope(exploreHomeJson());
    });
    final c = make();
    await c.load();
    fail = true;
    await c.load(force: true);
    expect(c.home.value, isNotNull);
    expect(c.offline.value, isFalse);
    expect(c.failed.value, isFalse);
  });

  test('a failure does not start the gap: Retry asks again at once', () async {
    var fail = true;
    kit.transport.when('GET', OutingPaths.explore, (_) {
      if (fail) throw _offline();
      return envelope(exploreHomeJson());
    });
    final c = make();
    await c.load();
    fail = false;
    await c.load();
    expect(c.home.value, isNotNull);
    expect(c.offline.value, isFalse);
  });

  test('signature changes with a card change only', () {
    final a = fullHome();
    final b = fullHome();
    expect(ExploreHomeController.signatureOf(a), ExploreHomeController.signatureOf(b));
    expect(ExploreHomeController.signatureOf(homeWith(trending: true)), isNot(ExploreHomeController.signatureOf(homeWith(upcoming: true))));
    expect(ExploreHomeController.signatureOf(homeWith(latestEvents: true)), isNot(ExploreHomeController.signatureOf(const ExploreHome())));
  });
}
