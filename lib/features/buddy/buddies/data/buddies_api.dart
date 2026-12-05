import '../../../../services/api_service.dart';
import '../../buddy_live.dart';
import '../../shared/buddy_api_base.dart';
import '../../shared/buddy_json.dart';
import '../../shared/buddy_result.dart';
import '../models/buddy_models.dart';

class BuddiesApi {
  const BuddiesApi();

  static List<ReportReason>? _reasons;

  static Future<BuddyResult<void>> _blockChange(Future<BuddyResult<void>> call) async {
    final r = await call;
    if (r is BuddyOk) BuddyLive.blocks.value++;
    return r;
  }

  /// Ok carries false when the block was done but the report with it was refused (`reportSent: false`).
  Future<BuddyResult<void>> block(String userId, {ReportInput? alsoReport, String? context}) => _blockChange(BuddyApiBase.run<bool>(() async =>
      BuddyApiBase.dataOf(await ApiService.post('/users/$userId/block', {'alsoReport': alsoReport?.toJson(), 'context': context}))['reportSent'] != false));

  Future<BuddyResult<void>> unblock(String userId) =>
      _blockChange(BuddyApiBase.run(() async => ApiService.post('/users/$userId/unblock', const {})));

  Future<BuddyResult<BlockedList>> blocks({String? cursor}) => BuddyApiBase.run(() async => BlockedList.fromJson(BuddyApiBase.dataOf(
      await BuddyApiBase.read(() => ApiService.get('/users/me/blocks', params: BuddyApiBase.query({'cursor': cursor}))))));

  Future<BuddyResult<void>> report(String userId, {required String reasonId, String? note, required bool alsoBlock, required String context}) {
    final call = BuddyApiBase.run(
        () async => ApiService.post('/users/$userId/report', {'reasonId': reasonId, 'note': note, 'alsoBlock': alsoBlock, 'context': context}));
    return alsoBlock ? _blockChange(call) : call;
  }

  Future<BuddyResult<List<ReportReason>>> reportReasons() async {
    final cached = _reasons;
    if (cached != null) return BuddyOk(cached);
    final result = await BuddyApiBase.run(() async => [
          for (final r in BuddyApiBase.listOf(await BuddyApiBase.read(() => ApiService.get('/report-reasons', params: {'scope': 'User'}))))
            if (r is Map) ReportReason.fromJson(BuddyJson.map(r)),
        ]);
    if (result is BuddyOk<List<ReportReason>>) _reasons = result.value;
    return result;
  }

  Future<BuddyResult<BlockContext>> blockContext(String userId) => BuddyApiBase.run(() async =>
      BlockContext.fromJson(BuddyApiBase.dataOf(await BuddyApiBase.read(() => ApiService.get('/users/$userId/block-context')))));

  static void clearSessionCache() => _reasons = null;
}
