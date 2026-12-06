import 'package:get/get.dart';
import '../features/social/c/chat/dm_hub_bridge.dart';
import 'hub_link.dart';

/// Session facade over the one socket (`HubLink`): connects it, attaches the DM bridge and closes it on logout.
class ChatHubService extends GetxService {
  ChatHubService({HubLink? link}) : _link = link ?? HubLink.instance;

  static ChatHubService get to => Get.find();

  final HubLink _link;

  @override
  void onInit() {
    super.onInit();
    _link.addBuiltListener(DmHubBridge.attach);
    _link.addRevalidateListener(DmHubBridge.notifyReconnected);
  }

  @override
  void onClose() {
    _link.removeBuiltListener(DmHubBridge.attach);
    _link.removeRevalidateListener(DmHubBridge.notifyReconnected);
    super.onClose();
  }

  Future<void> connect() => _link.connect();

  /// Logout / account deletion only.
  Future<void> disconnect() async {
    DmHubBridge.detach();
    await _link.disconnect();
  }
}
