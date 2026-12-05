import 'package:flutter/foundation.dart' show ValueNotifier;

import '../../../services/api_service.dart';
import '../../../utils/keyset_page.dart';
import '../../../utils/paged_list_controller.dart';
import '../../buddy/shared/buddy_api_base.dart';
import '../../buddy/shared/buddy_json.dart';
import '../../explore/models/explore_models.dart';
import '../../plan_limits/item_limit_models.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';
import '../models/outing_requests.dart';
import 'outing_cache.dart';
import 'outing_errors.dart';
import 'outing_paths.dart';

class OutingWire {
  const OutingWire({required this.status, required this.body, this.etag});

  final int status;
  final Map<String, dynamic> body;
  final String? etag;
}

/// HTTP seam of the feature (the static ApiService in the app, a fake in tests). Refusals throw `DioException`.
abstract class OutingTransport {
  Future<OutingWire> get(String path, {Map<String, dynamic>? params, String? ifNoneMatch});

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body, {Map<String, String>? headers});

  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body);

  Future<Map<String, dynamic>> delete(String path);
}

class ApiOutingTransport implements OutingTransport {
  const ApiOutingTransport();

  @override
  Future<OutingWire> get(String path, {Map<String, dynamic>? params, String? ifNoneMatch}) async {
    final res = await ApiService.getRaw(path, params: params, headers: ifNoneMatch == null ? null : {'If-None-Match': ifNoneMatch});
    final data = res.data;
    return OutingWire(status: res.statusCode ?? 200, body: data is Map<String, dynamic> ? data : const {}, etag: res.headers.value('etag'));
  }

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body, {Map<String, String>? headers}) async {
    return ApiService.post(path, body, headers: headers);
  }

  @override
  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) => ApiService.put(path, body);

  @override
  Future<Map<String, dynamic>> delete(String path) => ApiService.deleteJson(path);
}

/// One write that the lists of plans and events must show; [removedId] = that outing was deleted.
class OutingChange {
  OutingChange({this.removedId});

  final String? removedId;
}

/// Reads and writes of plans and events. Every GET is single-flight per key and revalidated with its ETag; a write is
/// never retried automatically except create (idempotent by `clientTripId`).
class OutingRepository {
  OutingRepository({OutingTransport? transport, OutingCache? cache})
      : _t = transport ?? const ApiOutingTransport(),
        _cache = cache ?? OutingCache.instance;

  static OutingRepository instance = OutingRepository();

  final OutingTransport _t;
  final OutingCache _cache;
  final Map<String, Future<Object?>> _inFlight = {};

  OutingCache get cache => _cache;

  /// Set after every successful write that adds, removes or edits a listed outing; the list controllers listen.
  final changes = ValueNotifier<OutingChange?>(null);

  // Bumped with every list eviction: a list answer asked before it is not stored.
  int _listEpoch = 0;

  static const List<String> _listPaths = [
    OutingPaths.mine,
    OutingPaths.locked,
    OutingPaths.feed,
    OutingPaths.explore,
    OutingPaths.happening,
    OutingPaths.destinations,
  ];

  static bool _isList(String key) => _listPaths.any(key.contains);

  /// Drops every cached list, then tells the listeners. Call it only after a write, never after a read.
  void listsChanged({String? removedId}) {
    _evictLists();
    changes.value = OutingChange(removedId: removedId);
  }

  /// The next read of [path] asks anew instead of joining the one still running.
  void abandonRead(String path) => _inFlight.removeWhere((k, _) => k.contains(path));

  Future<OutingResult<T>> read<T>(String path, T Function(Map<String, dynamic>) parse, {Map<String, Object?>? params, bool force = false}) async {
    final query = params == null ? null : BuddyApiBase.query(params);
    final key = _cache.keyFor(path, query);
    final cached = key == null ? null : _cache.body(key);
    if (!force && key != null && cached != null && _cache.isFresh(key)) return OutingOk<T>(parse(BuddyApiBase.dataOf(cached)));
    final flight = key ?? '$path$query';
    final running = _inFlight[flight];
    if (running != null) return await running as OutingResult<T>;
    final future = _fetch<T>(path, parse, query, key);
    _inFlight[flight] = future;
    try {
      return await future;
    } finally {
      // A write may have dropped this flight and a newer one may hold the key now.
      if (identical(_inFlight[flight], future)) _inFlight.remove(flight);
    }
  }

  Future<OutingResult<T>> _fetch<T>(String path, T Function(Map<String, dynamic>) parse, Map<String, dynamic>? query, String? key) async {
    final stored = key == null ? null : _cache.body(key);
    final tag = stored == null ? null : _cache.etag(key!);
    final epoch = _listEpoch;
    final r = await BuddyApiBase.run(() async {
      final w = await BuddyApiBase.read(() => _t.get(path, params: query, ifNoneMatch: tag));
      final overtaken = epoch != _listEpoch && _isList(path);
      if (w.status == 304 && stored != null) {
        if (!overtaken) _cache.touch(key!);
        return parse(BuddyApiBase.dataOf(stored));
      }
      if (key != null && !overtaken) _cache.put(key, w.body, etag: w.etag);
      return parse(BuddyApiBase.dataOf(w.body));
    });
    final out = OutingResult.from(r);
    if (key != null && out.failureOrNull is OutingNotFound) _cache.evict(key);
    return out;
  }

  Future<OutingResult<T>> write<T>(Future<Map<String, dynamic>> Function() call, T Function(Map<String, dynamic>) parse, {bool retry = false}) async =>
      OutingResult.from(await BuddyApiBase.run(() async => parse(BuddyApiBase.dataOf(await (retry ? BuddyApiBase.read(call) : call())))));

  static void _none(Map<String, dynamic> _) {}

  // Outing.

  Future<OutingResult<OutingPage>> create(CreateOutingBody body) async {
    final r = await write(() => _t.post(OutingPaths.trips, body.toJson()), OutingPage.fromJson, retry: true);
    if (r is OutingOk<OutingPage>) listsChanged();
    return r;
  }

  Future<OutingResult<OutingPage>> page(String tripId, {bool force = false}) async {
    final r = await read(OutingPaths.trip(tripId), OutingPage.fromJson, force: force);
    switch (r) {
      case OutingOk<OutingPage>():
        final key = _cache.keyFor(OutingPaths.trip(tripId));
        final body = key == null ? null : _cache.body(key);
        if (body != null) await _cache.savePage(tripId, body);
      case OutingErr<OutingPage>(:final failure) when failure is OutingNotFound:
        await _cache.removePage(tripId);
      default:
        break;
    }
    return r;
  }

  /// Instant paint from disk (last 5 opened outings); null when never opened on this phone by this user.
  Future<OutingPage?> cachedPage(String tripId) async {
    final j = await _cache.readPage(tripId);
    return j == null ? null : OutingPage.fromJson(BuddyApiBase.dataOf(j));
  }

  Future<OutingResult<OutingPage>> update(String tripId, UpdateOutingBody body) =>
      _afterTripWrite(tripId, write(() => _t.put(OutingPaths.trip(tripId), body.toJson()), OutingPage.fromJson));

  Future<OutingResult<void>> delete(String tripId) async {
    final r = await write(() => _t.delete(OutingPaths.trip(tripId)), _none);
    if (r is OutingOk<void>) {
      _cache.evictTrip(tripId);
      await _cache.removePage(tripId);
      listsChanged(removedId: tripId);
    }
    return r;
  }

  Future<OutingResult<void>> complete(String tripId) => _afterTripWrite(tripId, write(() => _t.post(OutingPaths.complete(tripId), const {}), _none));

  Future<OutingResult<OutingPage>> travel(String tripId, TravelBody body) =>
      _afterTripWrite(tripId, write(() => _t.put(OutingPaths.travel(tripId), body.toJson()), OutingPage.fromJson));

  /// [listed] false = the write changes nothing a list card shows: the caches go, no list asks again.
  Future<OutingResult<T>> _afterTripWrite<T>(String tripId, Future<OutingResult<T>> call, {bool listed = true}) async {
    final r = await call;
    _cache.evictTrip(tripId);
    if (r is OutingOk<T>) listed ? listsChanged() : _evictLists();
    return r;
  }

  void _evictLists() {
    _listEpoch++;
    _cache.evictWhere(_isList);
    _inFlight.removeWhere((k, _) => _isList(k));
  }

  // Lists.

  Future<OutingResult<OutingPageOf<Outing>>> mine({String tab = OutingMineTab.mine, OutingKind? kind, String? cursor, int? limit, bool force = false}) async {
    final r = await read(OutingPaths.mine, (j) => OutingPageOf.fromJson(j, Outing.parse),
        params: {'tab': tab, 'kind': kind?.wire, 'cursor': cursor, 'limit': limit}, force: force);
    if (cursor == null && r is OutingOk<OutingPageOf<Outing>>) {
      final key = _cache.keyFor(OutingPaths.mine, BuddyApiBase.query({'tab': tab, 'kind': kind?.wire, 'limit': limit}));
      final body = key == null ? null : _cache.body(key);
      if (body != null) await _cache.saveSnapshot(_mineSnapshot(tab, kind), body);
    }
    return r;
  }

  /// First page of My Trips from disk, for the first paint and offline.
  Future<OutingPageOf<Outing>?> cachedMine({String tab = OutingMineTab.mine, OutingKind? kind}) async {
    final j = await _cache.readSnapshot(_mineSnapshot(tab, kind));
    return j == null ? null : OutingPageOf.fromJson(BuddyApiBase.dataOf(j), Outing.parse);
  }

  static String _mineSnapshot(String tab, OutingKind? kind) => 'mine:$tab:${kind?.wire ?? 'all'}';

  /// [all] = plans and events in one page (`kind=all`, [kind] must be null); dates go as `yyyy-MM-dd`. An old call sends today's query.
  Future<OutingResult<OutingPageOf<Outing>>> feed({
    OutingKind? kind,
    bool all = false,
    int? cityKey,
    String? who,
    bool? near,
    String? cursor,
    int? limit,
    FeedSort? sort,
    DateTime? from,
    DateTime? to,
    String? districtId,
    bool? around,
    int? days,
    bool force = false,
  }) {
    assert(!all || kind == null);
    return read(OutingPaths.feed, (j) => OutingPageOf.fromJson(j, Outing.parse),
        params: {
          'kind': all ? 'all' : kind?.wire,
          'cityKey': cityKey,
          'who': who,
          'near': near,
          'cursor': cursor,
          'limit': limit,
          'sort': sort?.wire,
          'from': BuddyJson.dateText(from),
          'to': BuddyJson.dateText(to),
          'districtId': districtId,
          'around': around,
          'days': days,
        },
        force: force);
  }

  // Explore and What's Happening (EXPLORE_ARCH 4.3 to 4.7).

  Future<OutingResult<ExploreHome>> exploreHome({bool force = false}) => read(OutingPaths.explore, ExploreHome.fromJson, force: force);

  Future<OutingResult<List<Destination>>> destinations({int? limit, bool force = false}) =>
      read(OutingPaths.destinations, Destination.listOf, params: {'limit': limit}, force: force);

  /// The see-all list, 20 a page (the server fixes the size).
  Future<OutingResult<OutingPageOf<Destination>>> destinationsPage({String? cursor, bool force = false}) =>
      read(OutingPaths.destinations, Destination.pageOf, params: {'cursor': cursor}, force: force);

  /// Advanced values ([sort], [active], [gender], [ageMin], [ageMax]) are sent only while `limits.peopleSearch` is on (the server refuses them otherwise).
  Future<OutingResult<PeopleGoing>> peopleGoing({
    required int cityKey,
    DateTime? from,
    DateTime? to,
    PeopleSort? sort,
    PeopleActive? active,
    PeopleGender? gender,
    int? ageMin,
    int? ageMax,
    String? cursor,
    bool force = false,
  }) =>
      read(OutingPaths.people, PeopleGoing.fromJson,
          params: {
            'cityKey': cityKey,
            'from': BuddyJson.dateText(from),
            'to': BuddyJson.dateText(to),
            'sort': sort?.wire,
            'active': active?.wire,
            'gender': gender?.wire,
            'ageMin': ageMin,
            'ageMax': ageMax,
            'cursor': cursor,
          },
          force: force);

  /// [cityKey] null = the viewer's own district; another district is a teleport (Travel mode).
  Future<OutingResult<HappeningHome>> happening({int? cityKey, bool force = false}) =>
      read(OutingPaths.happening, HappeningHome.fromJson, params: {'cityKey': cityKey}, force: force);

  Future<OutingResult<OutingPageOf<PersonCard>>> peopleNear({int? cityKey, String? cursor, int? limit, bool force = false}) =>
      read(OutingPaths.peopleNear, (j) => OutingPageOf.fromJson(j, PersonCard.fromJson),
          params: {'cityKey': cityKey, 'cursor': cursor, 'limit': limit}, force: force);

  Future<OutingResult<LockedItems>> locked({bool force = false}) => read(OutingPaths.locked, LockedItems.fromJson, force: force);

  // Places, cities.

  Future<OutingResult<OutingPlaces>> places(String tripId, {bool force = false}) => read(OutingPaths.places(tripId), OutingPlaces.fromJson, force: force);

  Future<OutingResult<OutingPlaces>> putPlaces(String tripId, PutPlacesBody body) =>
      _afterTripWrite(tripId, write(() => _t.put(OutingPaths.places(tripId), body.toJson()), OutingPlaces.fromJson), listed: false);

  Future<OutingResult<DistrictCities>> districtCities(GeoPoint point) =>
      write(() => _t.post(OutingPaths.districtCities, point.toJson()), DistrictCities.fromJson, retry: true);

  Future<OutingResult<NearestCity>> nearestCity(GeoPoint point) => write(() => _t.post(OutingPaths.nearestCity, point.toJson()), NearestCity.fromJson, retry: true);

  // Members, banned, leave.

  Future<OutingResult<OutingPageOf<MemberRow>>> members(String tripId, {String? cursor, bool force = false}) =>
      read(OutingPaths.members(tripId), (j) => OutingPageOf.fromJson(j, MemberRow.fromJson), params: {'cursor': cursor}, force: force);

  Future<OutingResult<void>> removeMember(String tripId, String userId) =>
      _afterTripWrite(tripId, write(() => _t.delete(OutingPaths.member(tripId, userId)), _none));

  Future<OutingResult<OutingPageOf<BannedMember>>> banned(String tripId, {String? cursor, bool force = false}) =>
      read(OutingPaths.banned(tripId), (j) => OutingPageOf.fromJson(j, BannedMember.fromJson), params: {'cursor': cursor}, force: force);

  Future<OutingResult<void>> unban(String tripId, String userId) =>
      _afterTripWrite(tripId, write(() => _t.delete(OutingPaths.unban(tripId, userId)), _none), listed: false);

  Future<OutingResult<void>> leave(String tripId) async {
    final r = await _afterTripWrite(tripId, write(() => _t.post(OutingPaths.leave(tripId), const {}), _none));
    if (r is OutingOk<void>) await _cache.removePage(tripId);
    return r;
  }

  // Invites (friends picker V1, invite V4, link V2).

  Future<OutingResult<OutingPageOf<InviteCandidate>>> inviteCandidates(String tripId, {String? q, String? cursor, bool force = false}) {
    final query = q?.trim();
    return read(OutingPaths.inviteCandidates(tripId), (j) => OutingPageOf.fromJson(j, InviteCandidate.fromJson),
        params: {'q': query == null || query.isEmpty ? null : query, 'cursor': cursor}, force: force);
  }

  Future<OutingResult<List<InviteOutcome>>> invite(String tripId, List<String> userIds, {required String clientRequestId}) => _afterTripWrite(
      tripId, write(() => _t.post(OutingPaths.invites(tripId), {'userIds': userIds, 'clientRequestId': clientRequestId}), InviteOutcome.listOf),
      listed: false);

  Future<OutingResult<void>> cancelInvite(String tripId, String userId) =>
      _afterTripWrite(tripId, write(() => _t.delete(OutingPaths.cancelInvite(tripId, userId)), _none), listed: false);

  Future<OutingResult<OutingInvite>> getInvite(String memberId) => read(OutingPaths.invite(memberId), OutingInvite.fromJson, force: true);

  Future<OutingResult<void>> acceptInvite(String memberId) async {
    final r = await write(() => _t.post(OutingPaths.acceptInvite(memberId), const {}), _none);
    if (r is OutingOk<void>) listsChanged();
    return r;
  }

  Future<OutingResult<void>> declineInvite(String memberId) => write(() => _t.post(OutingPaths.declineInvite(memberId), const {}), _none);

  Future<OutingResult<InviteLink>> inviteLink(String tripId) => read(OutingPaths.inviteLink(tripId), InviteLink.fromJson, force: true);

  Future<OutingResult<InviteLink>> rotateInviteLink(String tripId) => write(() => _t.post(OutingPaths.rotateInviteLink(tripId), const {}), InviteLink.fromJson);

  // Chat mute (PUT /social/chat/rooms/{id}/mute).

  Future<OutingResult<Map<String, dynamic>>> muteChat(String roomId, bool muted) =>
      write(() => _t.put(OutingPaths.chatMute(roomId), {'muted': muted}), (j) => j);

  static Map<String, dynamic> dataOf(Map<String, dynamic> res) => BuddyJson.map(res['data']);
}

/// For a PagedListController fetch: the page, or a throw ([PagedOffline], else the typed [OutingFailure]).
extension OutingKeysetPage<T> on OutingResult<OutingPageOf<T>> {
  KeysetPage<T> toKeysetPage() => switch (this) {
        OutingOk<OutingPageOf<T>>(:final value) => KeysetPage<T>(items: value.items, nextCursor: value.nextCursor),
        OutingErr<OutingPageOf<T>>(:final failure) => throw failure is OutingOffline ? const PagedOffline() : failure,
      };
}
