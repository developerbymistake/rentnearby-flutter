import 'package:package_info_plus/package_info_plus.dart';

import '../../../../services/api_service.dart';
import '../../../buddy/shared/buddy_api_base.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../../outings/models/outing_inbox_models.dart';
import '../../../outings/models/outing_models.dart';
import '../../../outings/models/outing_places.dart';
import '../social_models.dart';

class SocialMeApi {
  const SocialMeApi();

  Future<BuddyResult<SocialMe>> me() =>
      BuddyApiBase.run(() async => SocialMe.fromJson(BuddyApiBase.dataOf(await BuddyApiBase.read(() => ApiService.get('/social/me')))));

  Future<BuddyResult<MyProfile>> completeOnboarding(Map<String, dynamic> body) =>
      BuddyApiBase.run(() async => MyProfile.fromJson(BuddyApiBase.dataOf(await ApiService.put('/social/me/onboarding', body))));

  Future<BuddyResult<MyProfile>> updateProfile(Map<String, dynamic> body) =>
      BuddyApiBase.run(() async => MyProfile.fromJson(BuddyApiBase.dataOf(await ApiService.put('/social/me/profile', body))));

  Future<BuddyResult<MyProfile>> updatePrivacy(Map<String, dynamic> body) =>
      BuddyApiBase.run(() async => MyProfile.fromJson(BuddyApiBase.dataOf(await ApiService.put('/social/me/privacy', body))));

  Future<BuddyResult<void>> updateArea(String districtId) => BuddyApiBase.run(() async => ApiService.put('/social/me/area', {'districtId': districtId}));

  Future<BuddyResult<void>> acceptGuidelines() => BuddyApiBase.run(() async => ApiService.post('/social/me/guidelines', <String, dynamic>{}));

  Future<BuddyResult<TravellerProfile>> traveller(String userId) => BuddyApiBase.run(() async =>
      TravellerProfile.fromJson(BuddyApiBase.dataOf(await BuddyApiBase.read(() => ApiService.get('/social/travellers/$userId')))));

  /// Event city from the device point (never stored in a log: body, not query).
  Future<BuddyResult<EventCityResult>> setEventCity(GeoPoint point) =>
      BuddyApiBase.run(() async => EventCityResult.fromJson(BuddyApiBase.dataOf(await ApiService.put('/social/me/event-city', point.toJson()))));

  Future<BuddyResult<void>> setPlusBadge(bool show) => BuddyApiBase.run(() async => ApiService.put('/social/me/plus-badge', {'show': show}));

  Future<BuddyResult<ProfileViews>> profileViews({String? cursor}) => BuddyApiBase.run(() async => ProfileViews.fromJson(BuddyApiBase.dataOf(
      await BuddyApiBase.read(() => ApiService.get('/social/profile-views', params: BuddyApiBase.query({'cursor': cursor}))))));

  /// P11; `X-App-Version` is the only extra (D7). One `clientRequestId` per screen instance, kept across retries.
  Future<BuddyResult<void>> sendFeedback(String text, {required String clientRequestId}) => BuddyApiBase.run(() async {
        final version = await _appVersion();
        await ApiService.post('/social/feedback', {'text': text.trim(), 'clientRequestId': clientRequestId},
            headers: version == null ? null : {'X-App-Version': version});
      });

  static Future<String?> _appVersion() async {
    try {
      return (await PackageInfo.fromPlatform().timeout(const Duration(seconds: 2))).version;
    } catch (_) {
      return null;
    }
  }
}
