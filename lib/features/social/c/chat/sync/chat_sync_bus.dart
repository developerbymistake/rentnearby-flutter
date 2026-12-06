import 'dart:async';

enum ChatSyncReason { resume, reconnect, push, timer, connectivity, manual, resyncHint }

class ChatSyncEvent {
  const ChatSyncEvent(this.reason, {this.roomId, this.heads});

  final ChatSyncReason reason;
  final String? roomId;
  final Map<String, int>? heads;
}

/// One app-wide trigger line: whoever sees a reason to re-check (resume, socket back, push, hint) fires, sync owners listen.
class ChatSyncBus {
  ChatSyncBus();

  static ChatSyncBus instance = ChatSyncBus();

  final StreamController<ChatSyncEvent> _ctrl = StreamController<ChatSyncEvent>.broadcast(sync: true);

  Stream<ChatSyncEvent> get stream => _ctrl.stream;

  void fire(ChatSyncReason reason, {String? roomId, Map<String, int>? heads}) {
    if (_ctrl.isClosed) return;
    _ctrl.add(ChatSyncEvent(reason, roomId: roomId, heads: heads));
  }

  Future<void> dispose() => _ctrl.close();
}
