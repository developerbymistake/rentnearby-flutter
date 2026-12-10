import 'dart:async';

import 'package:bakhli/features/buddy/buddy_live.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/explore/next_up/next_up_controller.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_repository.dart';
import 'package:bakhli/features/social/shared/social_live.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../social/shared/social_test_support.dart' show initSocialTestStorage;
import 'next_up_kit.dart';

DioException _offline() => DioException(requestOptions: RequestOptions(path: nextUpPath), type: DioExceptionType.connectionError);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ExploreRepoKit kit;
  late DateTime now;
  var user = 'user-a';
  late MemoryOutingBox box;
  setUpAll(initSocialTestStorage);

  setUp(() {
    Get.testMode = true;
    Get.reset();
    kit = ExploreRepoKit();
    now = nextUpNow();
    user = 'user-a';
    box = MemoryOutingBox();
  });
  tearDown(Get.reset);

  NextUpController make() => Get.put(NextUpController(repository: kit.repo, clock: () => now, userIdOf: () => user, tabs: () => (stays: true, taxi: true), box: box));

  int calls() => kit.transport.calls.where((c) => c.path == nextUpPath).length;

  void answer(Object? Function() body) => kit.transport.when('GET', nextUpPath, (_) => envelope(body()));

  test('registering makes no call; load fills the items; no query values', () async {
    answer(nextUpSample);
    final c = make();
    expect(calls(), 0);
    await c.load();
    expect(calls(), 1);
    expect(c.items.length, 2);
    expect(kit.transport.calls.single.params, isNull);
  });

  test('an equal answer does not rebuild the card', () async {
    answer(nextUpSample);
    final c = make();
    var changes = 0;
    final w = ever(c.items, (_) => changes++);
    await c.load();
    final afterFirst = changes;
    expect(afterFirst, greaterThan(0));
    await c.load();
    expect(changes, afterFirst);
    w.dispose();
  });

  test('nothing held and the call fails (offline, 404 old server, 500): no card', () async {
    for (final error in [_offline(), refusal(nextUpPath, 404, 'NotFound'), refusal(nextUpPath, 500, 'ServerError')]) {
      kit.transport.when('GET', nextUpPath, (_) => throw error);
      final c = make();
      await c.load();
      expect(c.items, isEmpty);
      Get.delete<NextUpController>(force: true);
    }
  });

  test('a failed reload on a later day keeps the items, ages their counts and drops what is out of its phase', () async {
    var fail = false;
    kit.transport.when('GET', nextUpPath, (_) {
      if (fail) throw refusal(nextUpPath, 404, 'NotFound');
      return envelope(feedJson([
        itemJson(tripId: 'run', phase: 'running', more: {'startDate': '2026-11-26', 'endDate': '2026-11-28', 'dayNumber': 2, 'totalDays': 3}),
        itemJson(tripId: 'up', daysLeft: 3, more: {'startDate': '2026-11-30', 'endDate': '2026-12-02'}),
      ]));
    });
    final c = make();
    await c.load();
    fail = true;
    // 18:29 UTC is still the same IST day, 18:30 is the next one.
    now = DateTime.utc(2026, 11, 27, 18, 29);
    await c.load();
    expect(c.items.map((i) => (i.tripId, i.dayNumber, i.daysLeft)), [('run', 2, null), ('up', null, 3)]);
    now = DateTime.utc(2026, 11, 27, 18, 30);
    await c.load();
    expect(c.items.map((i) => (i.tripId, i.dayNumber, i.daysLeft)), [('run', 3, null), ('up', null, 2)]);
    now = DateTime.utc(2026, 11, 29, 20);
    await c.load();
    expect(c.items, isEmpty);
  });

  test('the last answer is painted from disk before the server answers, per user', () async {
    answer(() => feedJson([itemJson()]));
    final first = make();
    await first.load();
    expect(box.data[NextUpController.storageKey('user-a')], isNotNull);
    Get.delete<NextUpController>(force: true);

    kit.transport.when('GET', nextUpPath, (_) => throw _offline());
    final again = make();
    final running = again.load();
    expect(again.items.single.title, 'Nainital with friends');
    await running;
    expect(again.items.length, 1);
    Get.delete<NextUpController>(force: true);

    user = 'user-b';
    final other = make();
    await other.load();
    expect(other.items, isEmpty);
  });

  test('offline with items of today keeps them', () async {
    var fail = false;
    kit.transport.when('GET', nextUpPath, (_) {
      if (fail) throw _offline();
      return envelope(nextUpSample());
    });
    final c = make();
    await c.load();
    fail = true;
    await c.load();
    expect(c.items.length, 2);
  });

  test('money, shared trips and join request signals reload once, only after the first load', () async {
    answer(nextUpSample);
    final c = make();
    BuddyLive.homeCard.value++;
    await Future<void>.delayed(NextUpController.pushDebounce + const Duration(milliseconds: 100));
    expect(calls(), 0);
    await c.load();
    BuddyLive.homeCard.value++;
    BuddyLive.sharedTrips.value++;
    SocialLive.joinRequests.value++;
    await Future<void>.delayed(NextUpController.pushDebounce + const Duration(milliseconds: 100));
    expect(calls(), 2);
  });

  test('the first card starts open, the next folded; a choice stays', () {
    final c = make();
    expect(c.isFolded('a', 0), isFalse);
    expect(c.isFolded('b', 1), isTrue);
    c.toggleFold('b', 1);
    expect(c.isFolded('b', 0), isFalse);
    expect(c.isFolded('b', 1), isFalse);
  });

  test('an empty answer removes the card at once (settled)', () async {
    var body = nextUpSample();
    answer(() => body);
    final c = make();
    await c.load();
    body = feedJson([]);
    await c.load();
    expect(c.items, isEmpty);
  });

  test('a reload asked while one runs asks once more (the first answer may be older than the write)', () async {
    var round = 0;
    answer(() => ++round == 1 ? nextUpSample() : feedJson([itemJson()]));
    final gate = Completer<void>();
    kit.transport.gate = gate;
    final c = make();
    final a = c.load();
    final b = c.load();
    final d = c.load();
    gate.complete();
    await Future.wait([a, b, d]);
    expect(calls(), 2);
    expect(c.items.length, 1);
  });

  test('a write of this user reloads; before Explore was built it does not', () async {
    answer(nextUpSample);
    final c = make();
    kit.repo.changes.value = OutingChange();
    expect(calls(), 0);
    await c.load();
    kit.repo.changes.value = OutingChange();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls(), 2);
  });

  test('pushes are debounced into one reload; ignored before the first load', () async {
    answer(nextUpSample);
    final c = make();
    NextUpController.onPushIfRegistered();
    await Future<void>.delayed(NextUpController.pushDebounce + const Duration(milliseconds: 100));
    expect(calls(), 0);
    await c.load();
    NextUpController.onPushIfRegistered();
    NextUpController.onPushIfRegistered();
    await Future<void>.delayed(NextUpController.pushDebounce + const Duration(milliseconds: 100));
    expect(calls(), 2);
  });

  test('the Explore controller brings the card with it and takes it away; no call of its own', () async {
    answer(nextUpSample);
    Get.put(ExploreHomeController(repository: kit.repo, userIdOf: () => user));
    expect(NextUpController.maybe, isNotNull);
    expect(calls(), 0);
    await NextUpController.maybe!.load();
    expect(calls(), 1, reason: 'the card reads through the same repository');
    Get.delete<ExploreHomeController>(force: true);
    expect(NextUpController.maybe, isNull);
  });

  test('the push seam does nothing when the controller is not registered', () {
    expect(NextUpController.onPushIfRegistered, returnsNormally);
    expect(Get.isRegistered<NextUpController>(), isFalse);
  });
}
