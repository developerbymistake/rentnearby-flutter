import 'package:get/get.dart';

import 'models/friend_models.dart';

/// One friend state per person for the whole session, so every button of that person flips together.
class FriendStateStore extends GetxService {
  static FriendStateStore get to => Get.isRegistered<FriendStateStore>() ? Get.find<FriendStateStore>() : Get.put(FriendStateStore(), permanent: true);

  final states = <String, FriendState>{}.obs;
  final _busy = <String>{}.obs;

  FriendState of(String userId, [FriendState fallback = FriendState.none]) => states[userId] ?? fallback;

  bool isBusy(String userId) => _busy.contains(userId);

  /// A fresh server answer wins, except while this phone is changing that person (the write answer lands next).
  void fromServer(String userId, FriendState state) {
    if (userId.isEmpty || _busy.contains(userId)) return;
    set(userId, state);
  }

  void set(String userId, FriendState state) {
    if (userId.isEmpty || states[userId] == state) return;
    states[userId] = state;
  }

  /// Single flight per person: false when a change for [userId] is already running.
  bool begin(String userId) => _busy.add(userId);

  void end(String userId) => _busy.remove(userId);

  void clear() {
    _busy.clear();
    states.clear();
  }
}
