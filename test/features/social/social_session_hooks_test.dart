import 'package:bakhli/features/friends/controllers/friend_quota_controller.dart';
import 'package:bakhli/features/friends/friend_state_store.dart';
import 'package:bakhli/features/outings/data/outing_cache.dart';
import 'package:bakhli/features/outings/data/outing_draft_store.dart';
import 'package:bakhli/features/social/c/chat/sync/room_cache_store.dart';
import 'package:bakhli/features/social/social_session_hooks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Cache extends OutingCache {
  _Cache() : super(box: MemoryOutingBox(), currentUser: () => 'u1');

  final wiped = <String>[];

  @override
  Future<void> wipeFor(String userId) async => wiped.add(userId);
}

class _Drafts extends OutingDraftStore {
  _Drafts() : super(box: MemoryOutingBox(), currentUser: () => 'u1');

  int wipes = 0;

  @override
  Future<void> wipe() async => wipes++;
}

class _Rooms extends RoomCacheStore {
  _Rooms() : super(box: MemoryOutingBox(), currentUser: () => 'u1');

  final wiped = <String>[];

  @override
  Future<void> wipeFor(String userId) async => wiped.add(userId);
}

void main() {
  late RoomCacheStore roomsBefore;
  late _Rooms rooms;
  late OutingCache cacheBefore;
  late OutingDraftStore draftsBefore;
  late _Cache cache;
  late _Drafts drafts;

  setUp(() {
    Get.testMode = true;
    cacheBefore = OutingCache.instance;
    draftsBefore = OutingDraftStore.instance;
    roomsBefore = RoomCacheStore.instance;
    RoomCacheStore.instance = rooms = _Rooms();
    OutingCache.instance = cache = _Cache();
    OutingDraftStore.instance = drafts = _Drafts();
  });

  tearDown(() {
    RoomCacheStore.instance = roomsBefore;
    OutingCache.instance = cacheBefore;
    OutingDraftStore.instance = draftsBefore;
    Get.reset();
  });

  test('session end wipes the outing cache of that user and every create draft', () async {
    await SocialSessionHooks.wipeOutings('u1');
    expect(cache.wiped, ['u1']);
    expect(rooms.wiped, ['u1']);
    expect(drafts.wipes, 1);
  });

  test('no user id: the drafts still go, no cache key is guessed', () async {
    await SocialSessionHooks.wipeOutings(null);
    await SocialSessionHooks.wipeOutings('');
    expect(cache.wiped, isEmpty);
    expect(rooms.wiped, isEmpty);
    expect(drafts.wipes, 2);
  });

  test('logout clears and removes the friend state and the friend quota', () {
    FriendStateStore.to;
    FriendQuotaController.to;
    SocialSessionHooks.onLogout();
    expect(Get.isRegistered<FriendStateStore>(), isFalse);
    expect(Get.isRegistered<FriendQuotaController>(), isFalse);
  });

  test('logout without the friend controllers creates none of them', () {
    SocialSessionHooks.onLogout();
    expect(Get.isRegistered<FriendStateStore>(), isFalse);
    expect(Get.isRegistered<FriendQuotaController>(), isFalse);
  });
}
