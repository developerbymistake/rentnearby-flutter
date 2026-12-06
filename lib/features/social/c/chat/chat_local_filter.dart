import '../../../../models/conversation_model.dart';
import 'chat_criteria.dart';
import 'models/chat_models.dart';

/// The Unread and Friends chips applied to rows that are already loaded; the server answer replaces it when it arrives.
abstract final class ChatLocalFilter {
  static List<ChatRoomModel> rooms(Iterable<ChatRoomModel> rows, ChatCriteria c) => [
        for (final r in rows)
          if ((!c.unread || r.unread > 0) && (!c.friends || r.peerIsFriend)) r,
      ];

  static List<ConversationModel> conversations(Iterable<ConversationModel> rows, ChatCriteria c) => [
        for (final r in rows)
          if (!c.unread || r.unreadCount > 0) r,
      ];
}
