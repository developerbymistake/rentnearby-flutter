import 'package:get/get.dart';

import '../../../outings/data/outing_errors.dart';
import '../../../outings/data/outing_repository.dart';

/// Per-room mute of plan and event chats (`PUT /social/chat/rooms/{id}/mute`). The last known value of each room comes from
/// the room DTO (`muted`) and is shared by the chat menu (C1) and the page menu (C5b).
abstract final class ChatMute {
  static final RxMap<String, bool> _muted = <String, bool>{}.obs;

  static bool? of(String roomId) => _muted[roomId];

  static void remember(String roomId, bool muted) {
    if (roomId.isEmpty || _muted[roomId] == muted) return;
    _muted[roomId] = muted;
  }

  static void forgetAll() => _muted.clear();

  /// Optimistic flip with rollback; returns the failure, or null when the server holds the new value.
  static Future<OutingFailure?> set(String roomId, bool muted, {OutingRepository? repo}) async {
    final before = _muted[roomId];
    remember(roomId, muted);
    final r = await (repo ?? OutingRepository.instance).muteChat(roomId, muted);
    switch (r) {
      case OutingOk<Map<String, dynamic>>(:final value):
        final m = value['muted'];
        if (m is bool) remember(roomId, m);
        return null;
      case OutingErr<Map<String, dynamic>>(:final failure):
        if (before == null) {
          _muted.remove(roomId);
        } else {
          _muted[roomId] = before;
        }
        return failure;
    }
  }
}
