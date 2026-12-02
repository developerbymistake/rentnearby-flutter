import 'dart:async';
import 'dart:math';

import 'package:get/get.dart';

import '../../buddy/buddy_live.dart';
import '../../outings/data/outing_cache.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/controllers/my_outings_controller.dart';
import 'social_me_controller.dart';

/// `PlanChanged {tripId, scope}` scopes (ids only).
abstract final class PlanScopes {
  static const String requests = 'requests';
  static const String members = 'members';
  static const String page = 'page';
  static const String places = 'places';
  static const String limits = 'limits';
  static const String friends = 'friends';
  static const String friendRequests = 'friendRequests';

  static const List<String> all = [requests, members, page, places, limits, friends, friendRequests];

  /// Scopes answered by ONE `/social/me` refetch.
  static const Set<String> me = {limits, friends, friendRequests};
}

abstract final class SocialLive {
  static const String hubEvent = 'SocialChanged';
  static const String planEvent = 'PlanChanged';

  static final RxInt joinRequests = 0.obs;

  /// Friend list / friend requests changed: lists that are on screen refetch; nothing else does.
  static final RxInt friends = 0.obs;
  static final RxInt friendRequests = 0.obs;

  /// After a hub reconnect plus a random 0-10 s: only the visible screen revalidates.
  static final RxInt revalidateVisible = 0.obs;

  static final Map<String, RxInt> _trip = {};

  /// Bumped (debounced) for one outing and one scope (`requests`, `members`, `page`, `places`); the page controller of that
  /// outing listens only while it is on screen.
  static RxInt trip(String tripId, String scope) => _trip.putIfAbsent('$tripId|$scope', () => 0.obs);

  static void forgetTrip(String tripId) => _trip.removeWhere((k, _) => k.startsWith('$tripId|'));

  static const Duration debounce = Duration(seconds: 2);
  static const int jitterMs = 2000;

  static Random random = Random();
  static Future<void> Function()? meRefresher;
  static void Function(String tripId)? onTripHint;

  static final Map<String, Timer> _timers = {};
  static bool _meRunning = false;
  static bool _meDirty = false;

  static void onHubEvent(List<Object?>? args) {
    final first = args == null || args.isEmpty ? null : args.first;
    final scope = first is Map ? first['scope'] : null;
    if (scope is String) onScope(scope);
  }

  static void onPlanChangedEvent(List<Object?>? args) {
    final hint = PlanChanged.fromJson(args == null || args.isEmpty ? null : args.first);
    if (hint != null) onPlanChanged(hint);
  }

  /// One scope = ONE targeted refetch, trailing debounce 2 s + random 0-2 s.
  static void onPlanChanged(PlanChanged hint) {
    final id = hint.tripId;
    switch (hint.scope) {
      case PlanScopes.limits:
        _later('me', _refreshMe);
      case PlanScopes.friends:
        _later('me', _refreshMe);
        _later('friends', () {
          friends.value++;
          BuddyLive.buddies.value++;
        });
      case PlanScopes.friendRequests:
        _later('me', _refreshMe);
        _later('friendRequests', () {
          friendRequests.value++;
          BuddyLive.buddies.value++;
        });
      case PlanScopes.requests:
      case PlanScopes.members:
      case PlanScopes.page:
      case PlanScopes.places:
        if (id == null) return;
        _later('$id|${hint.scope}', () {
          OutingCache.instance.evictTrip(id);
          // A removed member must not reopen the old page from disk (SEC-14).
          if (hint.scope == PlanScopes.members || hint.scope == PlanScopes.page) unawaited(OutingCache.instance.removePage(id));
          onTripHint?.call(id);
          trip(id, hint.scope).value++;
          if (hint.scope == PlanScopes.requests) joinRequests.value++;
        });
    }
  }

  static void _later(String key, void Function() run) {
    _timers[key]?.cancel();
    _timers[key] = Timer(debounce + Duration(milliseconds: random.nextInt(jitterMs + 1)), () {
      _timers.remove(key);
      run();
    });
  }

  static Future<void> _refreshMe() async {
    if (_meRunning) {
      _meDirty = true;
      return;
    }
    _meRunning = true;
    try {
      do {
        _meDirty = false;
        final refresh = meRefresher ?? SocialMeController.maybe?.invalidate;
        if (refresh != null) await refresh();
      } while (_meDirty);
    } finally {
      _meRunning = false;
    }
  }

  static void onScope(String scope) {
    switch (scope) {
      case 'joinRequests':
      case 'myJoinRequests':
        joinRequests.value++;
      case 'tripInvites':
        BuddyLive.sharedTrips.value++;
        return;
      case 'limits':
        MyOutingsController.maybe?.reloadAll();
    }
    SocialMeController.maybe?.refreshQuiet();
  }

  static void reset() {
    joinRequests.value = 0;
    friends.value = 0;
    friendRequests.value = 0;
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _trip.clear();
    _meRunning = false;
    _meDirty = false;
  }
}
