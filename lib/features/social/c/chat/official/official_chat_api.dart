import '../../../../../services/api_service.dart';
import '../../../../buddy/shared/buddy_api_base.dart';
import '../../../../buddy/shared/buddy_json.dart';
import '../../../../buddy/shared/buddy_result.dart';
import '../../../shared/social_models.dart';
import 'official_chat_models.dart';

class OfficialChatApi {
  const OfficialChatApi();

  static const String _base = '/social/official-chat';

  Future<BuddyResult<OfficialPage>> messages({
    int? beforeSeq,
    int? afterSeq,
    int limit = 30,
  }) => BuddyApiBase.run(
    () async => OfficialPage.fromJson(
      BuddyApiBase.dataOf(
        await BuddyApiBase.read(
          () => ApiService.get(
            '$_base/messages',
            params: BuddyApiBase.query({
              'beforeSeq': beforeSeq,
              'afterSeq': afterSeq,
              'limit': limit,
            }),
          ),
        ),
      ),
    ),
  );

  Future<BuddyResult<ChatUnread>> read(int seq) => BuddyApiBase.run(
    () async => ChatUnread.fromJson(
      BuddyJson.mapOrNull(
        BuddyApiBase.dataOf(await ApiService.put('$_base/read', {'seq': seq})),
      ),
    ),
  );

  Future<BuddyResult<void>> mute(bool muted) => BuddyApiBase.run(() async {
    await ApiService.put('$_base/mute', {'muted': muted});
  });
}
