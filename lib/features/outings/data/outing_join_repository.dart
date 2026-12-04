import '../models/outing_inbox_models.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import 'outing_errors.dart';
import 'outing_paths.dart';
import 'outing_repository.dart';

/// Join requests, invite-link preview / redeem and the requests inbox (the old `JoinApi` on the new paths).
/// One `clientRequestId` per screen instance is passed in by the caller and kept across retries.
class OutingJoinRepository {
  OutingJoinRepository({OutingTransport? transport, OutingRepository? reads})
      : _t = transport ?? const ApiOutingTransport(),
        _reads = reads ?? OutingRepository.instance;

  static OutingJoinRepository instance = OutingJoinRepository();

  final OutingTransport _t;
  final OutingRepository _reads;

  static void _none(Map<String, dynamic> _) {}

  /// 202 requested (public) or 200 joined (friend of the owner on a friends outing). The note is not sent (one tap).
  Future<OutingResult<JoinResult>> send(String tripId, {required String clientRequestId}) => _afterTrip(
      tripId,
      _reads.write(() => _t.post(OutingPaths.joinRequests(tripId), {'clientRequestId': clientRequestId, 'note': null}), JoinResult.fromJson,
          retry: true));

  Future<OutingResult<void>> cancel(String tripId) => _afterTrip(tripId, _reads.write(() => _t.delete(OutingPaths.myJoinRequest(tripId)), _none));

  Future<OutingResult<OutingPageOf<JoinRequestRow>>> list(String tripId, {String? cursor, bool force = false}) =>
      _reads.read(OutingPaths.joinRequests(tripId), (j) => OutingPageOf.fromJson(j, JoinRequestRow.fromJson), params: {'cursor': cursor}, force: force);

  Future<OutingResult<void>> accept(String tripId, String requestId) =>
      _afterTrip(tripId, _reads.write(() => _t.post(OutingPaths.acceptJoin(requestId), const {}), _none));

  Future<OutingResult<void>> decline(String tripId, String requestId) =>
      _afterTrip(tripId, _reads.write(() => _t.post(OutingPaths.declineJoin(requestId), const {}), _none), listed: false);

  Future<OutingResult<InvitePreview>> preview(String code) =>
      _reads.write(() => _t.post(OutingPaths.previewInviteLink, {'code': code}), InvitePreview.fromJson, retry: true);

  Future<OutingResult<JoinResult>> redeem(String code, {required String clientRequestId}) async {
    final r = await _reads.write(() => _t.post(OutingPaths.redeemInviteLink, {'code': code, 'clientRequestId': clientRequestId}), JoinResult.fromJson,
        retry: true);
    if (r case OutingOk<JoinResult>(:final value)) {
      _reads.cache.evictTrip(value.tripId);
      _reads.listsChanged();
    }
    return r;
  }

  Future<OutingResult<OutingPageOf<RequestInboxRow>>> inbox({String? cursor, bool force = false}) =>
      _reads.read(OutingPaths.inbox, (j) => OutingPageOf.fromJson(j, RequestInboxRow.fromJson), params: {'cursor': cursor}, force: force);

  Future<OutingResult<OutingPageOf<NoticeRow>>> notices(NoticeTab tab, {String? cursor, bool force = false}) =>
      _reads.read(OutingPaths.notices, (j) => OutingPageOf.fromJson(j, NoticeRow.fromJson), params: {'tab': tab.wire, 'cursor': cursor}, force: force);

  Future<OutingResult<T>> _afterTrip<T>(String tripId, Future<OutingResult<T>> call, {bool listed = true}) async {
    final r = await call;
    _reads.cache.evictTrip(tripId);
    _reads.cache.evictWhere((k) => k.contains(OutingPaths.inbox) || k.contains(OutingPaths.mine));
    if (listed && r is OutingOk<T>) _reads.listsChanged();
    return r;
  }
}
