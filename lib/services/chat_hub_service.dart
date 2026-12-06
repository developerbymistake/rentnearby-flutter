import 'package:get/get.dart';
import 'package:signalr_netcore/signalr_client.dart';
import '../controllers/auth_controller.dart';
import '../controllers/chat_controller.dart';
import '../features/social/c/chat/dm_hub_bridge.dart';
import '../features/social/c/chat/sync/chat_telemetry.dart';
import 'hub_link.dart';

/// Chat facade over the one socket (`HubLink`); public API unchanged. Conversation membership moves by
/// JoinConversation / LeaveConversation on the same connection and is re-joined after every reconnect.
class ChatHubService extends GetxService {
  ChatHubService({HubLink? link, this.joinRetryDelays = const [Duration(milliseconds: 300), Duration(milliseconds: 900)]})
      : _link = link ?? HubLink.instance;

  static ChatHubService get to => Get.find();

  static const List<String> events = ['MessageReceived', 'MessageUpdated', 'UnreadCountChanged', 'MessagesRead', 'ConversationStatusChanged'];

  final HubLink _link;
  final List<Duration> joinRetryDelays;

  /// True when joining the open conversation failed after every retry; cleared by the next successful join.
  final RxBool joinFailed = false.obs;
  String? _activeConversationId;

  HubConnection? get currentConnection => _link.currentConnection;

  late final Map<String, MethodInvocationFunc> _own = {
    'MessageReceived': _onMessage,
    'MessageUpdated': _onUpdated,
    'UnreadCountChanged': _onUnread,
    'MessagesRead': _onRead,
    'ConversationStatusChanged': _onStatus,
  };

  @override
  void onInit() {
    super.onInit();
    for (final e in _own.entries) {
      _link.on(e.key, e.value);
    }
    _link.addBuiltListener(DmHubBridge.attach);
    _link.addConnectedListener(_reconcileGroupMembership);
    _link.addRevalidateListener(_revalidate);
  }

  @override
  void onClose() {
    for (final e in _own.entries) {
      _link.off(e.key, e.value);
    }
    _link.removeBuiltListener(DmHubBridge.attach);
    _link.removeConnectedListener(_reconcileGroupMembership);
    _link.removeRevalidateListener(_revalidate);
    super.onClose();
  }

  ChatController? get _chat => Get.isRegistered<ChatController>() ? Get.find<ChatController>() : null;

  String? get _myId => Get.isRegistered<AuthController>() ? Get.find<AuthController>().user.value?.id : null;

  Map<String, dynamic>? _first(List<Object?>? args) => args == null || args.isEmpty || args[0] is! Map ? null : Map<String, dynamic>.from(args[0] as Map);

  // The hub always pushes isMine=false; recompute it against the signed-in user.
  void _onMessage(List<Object?>? args) {
    final data = _first(args);
    if (data == null) return;
    try {
      final me = _myId;
      data['isMine'] = me != null && data['senderId'] == me;
      _chat?.applyIncomingMessage(data);
    } catch (_) {}
  }

  void _onUpdated(List<Object?>? args) {
    final data = _first(args);
    if (data == null) return;
    try {
      final me = _myId;
      data['isMine'] = me != null && data['senderId'] == me;
      _chat?.applyMessageUpdated(data);
    } catch (_) {}
  }

  void _onUnread(List<Object?>? args) {
    final data = _first(args);
    if (data == null) return;
    try {
      _chat?.applyUnreadCountChanged(data['conversationId'] as String, (data['unreadCount'] as num).toInt());
    } catch (_) {}
  }

  void _onRead(List<Object?>? args) {
    final data = _first(args);
    if (data == null) return;
    try {
      _chat?.applyMessagesRead(data);
    } catch (_) {}
  }

  void _onStatus(List<Object?>? args) {
    final data = _first(args);
    if (data == null) return;
    try {
      final me = _myId;
      final blockedBy = data['blockedByUserId'] as String?;
      _chat?.applyConversationStatusChanged(data['conversationId'] as String, data['status'] as String, isBlockedByMe: me != null && blockedBy == me);
    } catch (_) {}
  }

  // A reconnect gets a new ConnectionId: every group is gone and is joined again here (hub call only, no REST).
  Future<void> _reconcileGroupMembership() async {
    final active = _activeConversationId;
    if (active == null) return;
    for (var i = 0; i <= joinRetryDelays.length; i++) {
      if (_activeConversationId != active || !_link.isConnected) return;
      try {
        await _link.invokeOrThrow('JoinConversation', [active]);
        joinFailed.value = false;
        return;
      } catch (e) {
        if (i == joinRetryDelays.length) {
          joinFailed.value = true;
          ChatTelemetry.instance.error(ChatTelemetryNames.hubState, e);
          return;
        }
        await Future<void>.delayed(joinRetryDelays[i]);
      }
    }
  }

  // After the random 0-10 s jitter: refetch what was missed while the socket was down.
  void _revalidate() {
    final chat = _chat;
    if (chat != null) {
      chat.reloadPreservingPages();
      chat.fetchUnreadCount();
      chat.notifyHubReconnected();
    }
    DmHubBridge.notifyReconnected();
  }

  Future<void> connect() => _link.connect();

  Future<void> joinConversation(String conversationId) async {
    _activeConversationId = conversationId;
    await connect();
    await _reconcileGroupMembership();
  }

  Future<void> leaveConversation(String conversationId) async {
    if (_activeConversationId == conversationId) _activeConversationId = null;
    if (!_link.isConnected) return;
    await _link.invoke('LeaveConversation', [conversationId]);
  }

  /// Logout / account deletion only.
  Future<void> disconnect() async {
    DmHubBridge.detach();
    _activeConversationId = null;
    joinFailed.value = false;
    await _link.disconnect();
  }
}
