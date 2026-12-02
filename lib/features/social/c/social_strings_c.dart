abstract final class SocialStringsC {
  static const String traveller = 'TRAVELLER';
  static const String newToYou = 'New to you';
  static const String sayHi = 'Say hi';
  static const String noRequests = 'No chat requests';
  static const String delete = 'Delete';
  static String requestCount(int n) => n == 1 ? '1 chat request' : '$n chat requests';
  static String members(int n) => n == 1 ? '1 member' : '$n members';

  static const String disappear = 'Messages disappear after 24 hours';
  static const String today = 'Today';
  static const String yesterday = 'Yesterday';
  static const String writeMessage = 'Write a message';
  static const String replyFree = 'Reply for free';
  static const String send = 'Send';
  static const String masked = 'Numbers are hidden for your safety';
  static const String maskToken = '•••• hidden';
  static const String notSent = 'Not sent. Tap to retry';
  static const String safety = 'Never send money to someone you have not met.';
  static const String chatMorePlus = 'Chat more with Plus';
  static const String freeMessageUsedTitle = 'You sent your free message';
  static const String freeMessageUsedLine = 'Get Plus to keep chatting.';
  static const String awaitingTitle = 'Waiting for a reply';
  static String awaitingLine(String peer) => '$peer can reply to your message.';
  static const String limitTitle = 'You have used your new chats';
  static String receiverInfo(String peer) => '$peer is new to you. Reply for free, or delete.';
  static const String movedToPeople = 'Moved to Chats.';
  static const String cannotMessage = 'You cannot message this person.';
  static const String leftTrip = 'You left this trip chat.';
  static const String notAvailable = 'This person is not available';
  static const String noTripChat = 'This trip chat is not open yet.';
  static String joined(String name) => '$name joined the trip';
  static String left(String name) => '$name left the trip';

  static const String viewProfile = 'View profile';
  static String reportName(String name) => 'Report $name';
  static String blockName(String name) => 'Block $name';
  static const String membersItem = 'Members';
  static const String reportChat = 'Report';
  static const String leaveTrip = 'Leave trip';
  static const String whoCanSend = 'Who can send messages';
  static const String whoCanSendLine = 'Everyone on the trip can always read the chat.';
  static const String everyone = 'Everyone';
  static const String everyoneLine = 'All travellers on this trip';
  static const String onlyMe = 'Only me';
  static const String onlyMeLine = 'You post updates, others read';
  static const String reportMessage = 'Report message';
  static const String reportMessageTitle = 'Report this message?';
  static const String reportMessageBody = 'The sender is not told who reported. A copy of this chat goes to our team.';
  static const String reported = 'Thanks. We will look into it.';
  static const String deleteRequestTitle = 'Delete this message?';
  static const String deleteRequestBody = 'The chat is removed from your list. The sender is not told.';
  static const String deleted = 'Chat deleted';
  static const String sendFailed = 'Could not send. Try again.';

  static const String seePlus = 'See Plus';

  static String inactiveTrip(int n) => n == 1 ? 'Inactive: the Free plan allows 1 active trip' : 'Inactive: the Free plan allows $n active trips';
  static const String inactiveTripPlain = 'Inactive on the Free plan';
  static String inactiveTripOf(int? n) => n == null || n <= 0 ? inactiveTripPlain : inactiveTrip(n);
}
