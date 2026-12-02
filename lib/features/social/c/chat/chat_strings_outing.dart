import '../../../outings/models/outing_models.dart';
import '../../../outings/outing_strings.dart';

/// Chat copy (moved out of `social_strings_c.dart`, which keeps only the Plus lines; COPY_FOR_OWNER section 5).
abstract final class ChatStrings {
  static const String traveller = 'TRAVELLER';
  static const String newToYou = 'New to you';
  static const String sayHi = 'Say hi';
  static const String noChats = 'No chats yet';
  static const String noChatsLine = 'Say hi from a traveller\'s profile or a plan you joined.';
  static const String noTripChats = 'No plan chats yet';
  static const String noTripChatsLine = 'A plan chat starts when you create or join a plan.';
  static const String noRequests = 'No chat requests';
  static const String delete = 'Delete';
  static String requestCount(int n) => n == 1 ? '1 chat request' : '$n chat requests';
  static String members(int n) => n == 1 ? '1 member' : '$n members';

  static const String disappear = 'Messages disappear after 24 hours';
  static const String today = 'Today';
  static const String yesterday = 'Yesterday';
  static const String writeMessage = 'Message';
  static const String replyFree = 'Reply for free';
  static const String send = 'Send';
  static const String masked = 'Numbers are hidden for your safety';
  static const String maskToken = '•••• hidden';
  static const String notSent = 'Not sent. Tap to retry';
  static const String safety = 'Never send money to someone you have not met.';
  static String groupSafety(OutingKind k) => OutingStrings.chatBanner(k);
  static const String chatMorePlus = 'Plus to send';
  static const String freeMessageUsedTitle = 'You sent your free message';
  static const String freeMessageUsedLine = 'Get Plus to keep chatting.';
  static const String awaitingTitle = 'Waiting for a reply';
  static String awaitingLine(String peer) => '$peer can reply to your message.';
  static const String limitTitle = 'You have used your new chats';
  static String limitLine(int limit, {required bool free}) =>
      free ? 'Free: first message to $limit new people a day.' : 'First message to $limit new people a day.';
  static String receiverInfo(String peer) => '$peer is new to you. Reply for free, or delete.';
  static const String movedToPeople = 'Moved to Chats.';
  static const String cannotMessage = 'You cannot message this person.';
  static String leftOuting(OutingKind k) => 'You left this ${OutingStrings.word(k)}.';
  static String removedFromOuting(OutingKind k) => OutingStrings.removedFrom(k);
  static const String notAvailable = 'This person is not available';
  static String noTripChat(OutingKind k) => 'This ${OutingStrings.word(k)} chat is not open.';

  static const String viewProfile = 'View profile';
  static String reportName(String name) => 'Report $name';
  static String blockName(String name) => 'Block $name';
  static const String reportMessage = 'Report message';
  static const String reportMessageTitle = 'Report this message?';
  static const String reportMessageBody = 'The sender is not told who reported. A copy of this chat goes to our team.';
  static const String reported = 'Thanks. We will look into it.';
  static const String deleteRequestTitle = 'Delete this message?';
  static const String deleteRequestBody = 'The chat is removed from your list. The sender is not told.';
  static const String deleted = 'Chat deleted';
  static const String sendFailed = 'Could not send. Try again.';

  static const String whoCanSend = 'Who can send messages';
  static String whoCanSendLine(OutingKind k) => 'Everyone in the ${OutingStrings.word(k)} can always read the chat.';
  static const String everyone = 'Everyone';
  static String everyoneLine(OutingKind k) => 'All members of this ${OutingStrings.word(k)}';
  static const String onlyMe = 'Only me';
  static const String onlyMeLine = 'You post updates, others read';
  static String onlyOwnerSends(String name) => OutingStrings.onlyCanSend(name.trim().isEmpty ? 'the owner' : name.trim());

  static const String unmuteNotifications = 'Unmute notifications';
  static const String unmuteChat = 'Unmute chat';
}
