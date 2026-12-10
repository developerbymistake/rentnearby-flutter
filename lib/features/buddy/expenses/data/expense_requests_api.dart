import '../../../../services/api_service.dart';
import '../../shared/buddy_api_base.dart';
import '../../shared/buddy_result.dart';
import '../models/expense_models.dart';
import '../models/expense_request_models.dart';

/// Member expense requests. Online only: never queued.
class ExpenseRequestsApi {
  const ExpenseRequestsApi();

  Future<BuddyResult<ExpenseRequestList>> list(String tripId) => BuddyApiBase.run(() async => ExpenseRequestList.fromJson(
      BuddyApiBase.dataOf(await BuddyApiBase.read(() => ApiService.get('/trips/$tripId/expense-requests')))));

  Future<BuddyResult<void>> send(String tripId, String requestId, ExpenseRequestWrite body) =>
      BuddyApiBase.run(() async => ApiService.put('/trips/$tripId/expense-requests/$requestId', body.toJson()));

  Future<BuddyResult<ExpenseWriteResponse>> accept(String tripId, String requestId, {required String opId}) => BuddyApiBase.run(() async =>
      ExpenseWriteResponse.fromJson(BuddyApiBase.dataOf(await ApiService.post('/trips/$tripId/expense-requests/$requestId/accept', {'opId': opId}))));

  Future<BuddyResult<void>> reject(String tripId, String requestId, {String? reason}) => BuddyApiBase.run(
      () async => ApiService.post('/trips/$tripId/expense-requests/$requestId/reject', {'reason': ?reason}));

  /// Withdraws a waiting request, or removes the caller's rejected one.
  Future<BuddyResult<void>> remove(String tripId, String requestId) =>
      BuddyApiBase.run(() async => ApiService.deleteJson('/trips/$tripId/expense-requests/$requestId'));
}
