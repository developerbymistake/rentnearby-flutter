import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_draft_store.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every key starts with the user id; another account never reads it (R-S21)', () async {
    final box = MemoryOutingBox();
    var user = 'user-1';
    final cache = OutingCache(box: box, currentUser: () => user);
    expect(cache.keyFor('/trips/x'), startsWith('user-1|'));
    cache.put(cache.keyFor('/trips/x')!, {'data': 1});
    await cache.saveSnapshot('mine:mine:all', {'data': 1});
    expect(box.data.keys.every((k) => k.startsWith('user-1:')), isTrue);
    user = 'user-2';
    expect(cache.body(cache.keyFor('/trips/x')!), isNull);
    expect(await cache.readSnapshot('mine:mine:all'), isNull);
  });

  test('wipeFor removes memory and disk of that user only', () async {
    final box = MemoryOutingBox();
    var user = 'user-1';
    final cache = OutingCache(box: box, currentUser: () => user);
    cache.put(cache.keyFor('/trips/a')!, {'data': 1});
    await cache.savePage('a', {'data': 1});
    user = 'user-2';
    await cache.savePage('b', {'data': 2});
    await cache.wipeFor('user-1');
    expect(box.data.keys.any((k) => k.startsWith('user-1:')), isFalse);
    expect(box.data.keys.any((k) => k.startsWith('user-2:')), isTrue);
    user = 'user-1';
    expect(cache.body(cache.keyFor('/trips/a')!), isNull);
  });

  test('nobody signed in = nothing cached', () async {
    final cache = OutingCache(box: MemoryOutingBox(), currentUser: () => null);
    expect(cache.keyFor('/trips/a'), isNull);
    await cache.savePage('a', {'data': 1});
    expect(await cache.readPage('a'), isNull);
  });

  test('only the last 5 opened outings stay on disk', () async {
    final box = MemoryOutingBox();
    final cache = OutingCache(box: box, currentUser: () => 'u');
    for (var i = 0; i < 7; i++) {
      await cache.savePage('t$i', {'data': i});
    }
    expect(await cache.readPage('t0'), isNull);
    expect(await cache.readPage('t1'), isNull);
    expect(await cache.readPage('t6'), isNotNull);
    expect(box.data.keys.where((k) => k.startsWith('u:page:')).length, OutingCache.pagesKept);
  });

  test('draft store: round trip per user and kind, expiry and wipe', () async {
    final box = MemoryOutingBox();
    var user = 'user-1';
    final store = OutingDraftStore(box: box, currentUser: () => user);
    final now = DateTime(2026, 12, 2);
    await store.save(OutingKind.plan, {'clientTripId': 'c1', 'step': 3}, now: now);
    expect(await store.read(OutingKind.plan, now: now), {'clientTripId': 'c1', 'step': 3});
    expect(await store.read(OutingKind.event, now: now), isNull);
    user = 'user-2';
    expect(await store.read(OutingKind.plan, now: now), isNull);
    user = 'user-1';
    expect(await store.read(OutingKind.plan, now: now.add(const Duration(days: 8))), isNull, reason: 'older than 7 days is dropped');
    await store.save(OutingKind.event, {'clientTripId': 'c2'}, now: now);
    await store.wipe();
    expect(box.data, isEmpty);
  });
}
