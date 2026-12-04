/// The Chats chip and search the server filters by; [none] = the plain lists.
class ChatCriteria {
  const ChatCriteria({this.unread = false, this.friends = false, this.q = ''});

  static const ChatCriteria none = ChatCriteria();

  final bool unread;
  final bool friends;
  final String q;

  bool get isNone => !unread && !friends && q.isEmpty;

  @override
  bool operator ==(Object other) => other is ChatCriteria && other.unread == unread && other.friends == friends && other.q == q;

  @override
  int get hashCode => Object.hash(unread, friends, q);
}
