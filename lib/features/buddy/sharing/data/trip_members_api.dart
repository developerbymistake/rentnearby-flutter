import '../../../../services/api_service.dart';
import '../../shared/buddy_api_base.dart';
import '../../shared/buddy_json.dart';
import '../../shared/buddy_result.dart';

class TripMembersApi {
  const TripMembersApi();

  Future<BuddyResult<int>> expenseCount(String tripId, String userId) => BuddyApiBase.run(() async => BuddyJson.integer(BuddyApiBase.dataOf(
      await BuddyApiBase.read(() => ApiService.get('/trips/$tripId/members/$userId/expense-count')))['count']));
}
