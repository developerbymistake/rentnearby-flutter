import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/c/chat/official/official_chat_api.dart';
import 'package:bakhli/features/social/c/chat/official/official_chat_models.dart';
import 'package:bakhli/features/social/shared/social_models.dart';

OfficialMessage officialMsg(
  int seq, {
  String body =
      'Welcome to Bakhli!\n\nPlan trips with friends, join events near you and meet fellow travellers.\n\nNews and tips from the team will show up here.',
  String? link,
  DateTime? at,
  bool welcome = false,
}) => OfficialMessage(
  seq: seq,
  body: body,
  linkUrl: link,
  createdAt: at ?? DateTime.now().toUtc(),
  isWelcome: welcome,
);

class FakeOfficialApi extends OfficialChatApi {
  FakeOfficialApi({List<OfficialMessage>? items})
    : items = items ?? [officialMsg(1, welcome: true)];

  List<OfficialMessage> items;
  bool hasMore = false;
  bool muted = false;
  int lastRead = 0;
  BuddyResult<OfficialPage>? pageResult;
  BuddyResult<ChatUnread>? readResult;
  bool muteOk = true;
  final List<int?> afterCalls = [];
  final List<int?> beforeCalls = [];
  final List<int> reads = [];
  final List<bool> mutes = [];
  int loads = 0;

  @override
  Future<BuddyResult<OfficialPage>> messages({
    int? beforeSeq,
    int? afterSeq,
    int limit = 30,
  }) async {
    loads++;
    if (afterSeq != null) afterCalls.add(afterSeq);
    if (beforeSeq != null) beforeCalls.add(beforeSeq);
    final forced = pageResult;
    if (forced != null) return forced;
    final list = afterSeq != null
        ? items.where((m) => m.seq > afterSeq).toList()
        : beforeSeq != null
        ? items.where((m) => m.seq < beforeSeq).toList()
        : items;
    return BuddyOk(
      OfficialPage(
        items: list,
        hasMore: afterSeq == null && beforeSeq == null && hasMore,
        lastReadSeq: lastRead,
        muted: muted,
        maxSeq: items.isEmpty ? null : items.last.seq,
      ),
    );
  }

  @override
  Future<BuddyResult<ChatUnread>> read(int seq) async {
    reads.add(seq);
    return readResult ?? const BuddyOk(ChatUnread.zero);
  }

  @override
  Future<BuddyResult<void>> mute(bool value) async {
    mutes.add(value);
    return muteOk ? const BuddyOk<void>(null) : BuddyFailed<void>(message: 'x');
  }
}
