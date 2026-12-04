import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_paths.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../explore/friends_explore_model.dart';
import '../models/friend_models.dart';

/// Friend relationship calls (find, list, remove, requests, quota); block and report stay in `buddies_api.dart`.
class FriendsApi {
  FriendsApi({OutingTransport? transport, OutingRepository? reads})
      : _t = transport ?? const ApiOutingTransport(),
        _reads = reads ?? OutingRepository.instance;

  static FriendsApi instance = FriendsApi();

  final OutingTransport _t;
  final OutingRepository _reads;

  static void _none(Map<String, dynamic> _) {}

  Future<OutingResult<OutingPageOf<FriendItem>>> friends({String? q, String? cursor, bool force = false}) {
    final query = q?.trim();
    return _reads.read(OutingPaths.friends, (j) => OutingPageOf.fromJson(j, FriendItem.fromJson),
        params: {'q': query == null || query.isEmpty ? null : query, 'cursor': cursor}, force: force);
  }

  Future<OutingResult<void>> remove(String userId) => _changed(_reads.write(() => _t.delete(OutingPaths.friend(userId)), _none));

  Future<OutingResult<OutingPageOf<ReceivedFriendRequest>>> received({String? cursor, bool force = false}) => _reads.read(
      OutingPaths.friendRequests, (j) => OutingPageOf.fromJson(j, ReceivedFriendRequest.fromJson),
      params: {'box': FriendRequestBox.received.wire, 'cursor': cursor}, force: force);

  Future<OutingResult<OutingPageOf<SentFriendRequest>>> sent({String? cursor, bool force = false}) => _reads.read(
      OutingPaths.friendRequests, (j) => OutingPageOf.fromJson(j, SentFriendRequest.fromJson),
      params: {'box': FriendRequestBox.sent.wire, 'cursor': cursor}, force: force);

  /// One `clientRequestId` per screen instance, kept across retries (the server answers a replay with the same row).
  Future<OutingResult<FriendRequestCreated>> send(String toUserId, {required String clientRequestId, required FriendRequestSource source}) => _changed(
      _reads.write(() => _t.post(OutingPaths.friendRequests, {'toUserId': toUserId, 'clientRequestId': clientRequestId, 'source': source.wire}),
          FriendRequestCreated.fromJson,
          retry: true));

  Future<OutingResult<FriendAccepted>> accept(String requestId) =>
      _changed(_reads.write(() => _t.post(OutingPaths.acceptFriend(requestId), const {}), FriendAccepted.fromJson));

  Future<OutingResult<void>> decline(String requestId) => _changed(_reads.write(() => _t.post(OutingPaths.declineFriend(requestId), const {}), _none));

  Future<OutingResult<void>> cancel(String requestId) => _changed(_reads.write(() => _t.delete(OutingPaths.cancelFriend(requestId)), _none));

  Future<OutingResult<FriendQuota>> quota({bool force = true}) => _reads.read(OutingPaths.friendQuota, FriendQuota.fromJson, force: force);

  Future<OutingResult<FriendsExplore>> explore({String? cursor, bool force = false}) =>
      _reads.read(OutingPaths.friendsExplore, FriendsExplore.fromJson, params: {'cursor': cursor}, force: force);

  /// Username or QR lookup; null value = nobody found.
  Future<OutingResult<FoundPerson?>> find(String query, {required FriendRequestSource source}) =>
      _reads.write(() => _t.post(OutingPaths.findFriend, {'query': query.trim(), 'source': source.wire}), FoundPerson.fromResponse);

  Future<OutingResult<T>> _changed<T>(Future<OutingResult<T>> call) async {
    final r = await call;
    _reads.cache.evictWhere((k) => k.contains(OutingPaths.friends) || k.contains(OutingPaths.inbox));
    return r;
  }
}
