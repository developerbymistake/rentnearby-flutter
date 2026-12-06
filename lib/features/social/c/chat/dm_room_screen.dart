import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../design/extra/ext_chat.dart';
import '../../../../config/error_messages.dart';
import '../../../../utils/app_toast.dart';
import '../../../../services/hub_link.dart';
import '../../../../utils/input_formatters.dart';
import '../../../buddy/buddies/buddy_feedback.dart';
import '../../../buddy/buddies/models/buddy_models.dart';
import '../../../buddy/buddies/widgets/block_dialog.dart';
import '../../../buddy/buddies/widgets/report_sheet.dart';
import '../../../buddy/shared/buddy_format.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/buddy_result.dart';
import '../../../buddy/shared/widgets/buddy_confirm_box.dart';
import '../../../buddy/shared/widgets/buddy_snack.dart';
import '../../../outings/data/outing_errors.dart';
import '../../../outings/data/outing_repository.dart';
import '../../../outings/models/outing_models.dart';
import '../../../outings/outing_look.dart';
import '../../../outings/outing_strings.dart';
import '../../../outings/page/outing_page_menu.dart';
import '../../../outings/requests/outing_limit_prompt.dart';
import '../../../outings/requests/outing_members_sheet.dart';
import '../../../outings/social_routes.dart';
import '../../../plan_limits/item_limit_models.dart';
import '../../../plan_limits/locked_item_parts.dart';
import '../../../../config/app_routes.dart';
import '../../shared/social_error_types.dart';
import '../../shared/social_formats.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../../shared/social_strings.dart';
import '../../../friends/widgets/friend_list_parts.dart';
import '../../shared/widgets/safety_guidelines_sheet.dart';
import '../../shared/widgets/social_avatar_stack.dart';
import 'chat_strings_outing.dart';
import '../widgets/chat_room_header.dart';
import 'models/chat_models.dart';
import 'open_room_tracker.dart';
import 'report_message_dialog.dart';
import 'room_controller.dart';
import 'rooms_controller.dart';
import 'social_room_rows.dart';
import 'who_can_send_sheet.dart';

class DmRoomScreen extends StatefulWidget {
  const DmRoomScreen({super.key, this.roomId, this.userId, this.name, this.photoUrl, this.tripId, this.controller});

  final String? roomId;
  final String? userId;
  final String? name;
  final String? photoUrl;
  final String? tripId;
  final RoomController? controller;

  @override
  State<DmRoomScreen> createState() => _DmRoomScreenState();
}

class _DmRoomScreenState extends State<DmRoomScreen> {
  static const double _newPillFont = 13;
  static int _seq = 0;
  late final String _tag = 'dm_room_${_seq++}';
  late final RoomController _c;
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  final List<Worker> _workers = [];
  String? _trackedRoom;
  String? _lastKey;
  bool _sendBusy = false;
  final _newBelow = 0.obs;
  final _painter = TextPainter(textDirection: TextDirection.ltr, maxLines: 5);

  static const double _stickyBottom = 120;

  ListingTone get _tone => ListingTone.indigo;

  @override
  void initState() {
    super.initState();
    _c = Get.put(widget.controller ?? RoomController(roomId: widget.roomId, userId: widget.userId, tripId: widget.tripId), tag: _tag);
    _workers
      ..add(ever<ChatRoomModel?>(_c.room, _track))
      ..add(ever<List<ChatMessageModel>>(_c.messages, (_) => _onMessages()))
      ..add(ever<BuddyRefused<Object?>?>(_c.refusal, _onRefusal))
      ..add(ever<String?>(_c.bounced, _onBounced))
      ..add(ever<bool>(_c.repliedFree, (v) {
        if (v && mounted) BuddySnack.show(context, ChatStrings.movedToPeople);
      }));
    final id = widget.roomId;
    if (id != null) _track(null, id: id);
    _scroll.addListener(_onScroll);
    _c.guidelinesPrompt = _promptGuidelines;
    if (_c.isTrip) WidgetsBinding.instance.addPostFrameCallback((_) => _askOnEntry());
    _workers.add(ever<RoomView>(_c.view, (v) {
      if (v == RoomView.ready && _c.isTrip) _askOnEntry();
    }));
  }

  bool _entryAsked = false;

  void _askOnEntry() {
    if (_entryAsked || !mounted || SocialMeController.maybe?.me.value == null) return;
    _entryAsked = true;
    unawaited(_c.ensureGuidelinesOnEntry());
  }

  Future<bool> _promptGuidelines(bool group) async {
    if (!mounted) return false;
    return SafetyGuidelinesSheet.ask(
      context,
      firstName: _peerFirst,
      group: group,
      accept: () async => await (SocialMeController.maybe?.acceptGuidelines() ?? Future<String?>.value(SocialStrings.failed)),
    );
  }

  void _onScroll() {
    if (_newBelow.value > 0 && _nearBottom) _newBelow.value = 0;
    if (!_scroll.hasClients || !_c.hasOlder.value || _c.loadingOlder.value) return;
    final p = _scroll.position;
    if (p.pixels >= p.maxScrollExtent - DS.s(200)) unawaited(_loadOlder());
  }

  // The thread is reversed: older rows are added at the far end, so the offset from the bottom never moves.
  Future<void> _loadOlder() => _c.loadOlder();

  // Short threads shrink-wrap and sit at the top, as before the reversed list.
  static const _topAnchorRows = 12;

  static String _msgKey(ChatMessageModel m) => m.isLocal ? 'local_${m.clientMessageId}' : 'seq_${m.seq}';

  bool get _nearBottom => !_scroll.hasClients || _scroll.position.pixels <= _stickyBottom;

  void _onMessages() {
    if (_c.loadingOlder.value || _c.messages.isEmpty) return;
    final last = _c.messages.last;
    final key = _msgKey(last);
    if (key == _lastKey) return;
    _lastKey = key;
    if (_c.isMine(last) || last.isLocal || _nearBottom) {
      _newBelow.value = 0;
      _toBottom();
      return;
    }
    _newBelow.value++;
    _holdViewport();
  }

  // A reversed list grows at the bottom: raise the offset by the growth so the rows being read stay where they are.
  void _holdViewport() {
    if (!_scroll.hasClients) return;
    final pixels = _scroll.position.pixels;
    final extent = _scroll.position.maxScrollExtent;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final grown = _scroll.position.maxScrollExtent - extent;
      if (grown > 0) _scroll.jumpTo(pixels + grown);
    });
  }

  void _track(ChatRoomModel? r, {String? id}) {
    final roomId = id ?? r?.roomId;
    if (roomId == null || roomId == _trackedRoom) return;
    final old = _trackedRoom;
    if (old != null) OpenRoomTracker.close(old);
    _trackedRoom = roomId;
    OpenRoomTracker.open(roomId);
  }

  @override
  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    final tracked = _trackedRoom;
    if (tracked != null) OpenRoomTracker.close(tracked);
    _painter.dispose();
    _input.dispose();
    _inputFocus.dispose();
    _scroll
      ..removeListener(_onScroll)
      ..dispose();
    Get.delete<RoomController>(tag: _tag, force: true);
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(_scroll.position.minScrollExtent, duration: const Duration(milliseconds: 240), curve: Curves.fastOutSlowIn);
    });
  }

  void _onRefusal(BuddyRefused<Object?>? r) {
    if (r == null || !mounted) return;
    _c.refusal.value = null;
    final type = r.type;
    if (type == SocialErrorTypes.awaitingReply || type == SocialErrorTypes.guidelinesNotAccepted || type == SocialErrorTypes.onlyOwnerSends) return;
    final failure = OutingFailure.fromRefusal(type: type, status: r.statusCode, data: r.data);
    if (OutingLimitPrompt.handles(failure)) {
      unawaited(OutingLimitPrompt.show(context, failure));
      return;
    }
    if (type == SocialErrorTypes.textTooLong) return;
    if (failure is OutingReadOnlyFailure) return;
    ErrorMessages.show(r, kind: _c.outingKind, fallback: ChatStrings.sendFailed);
  }

  void _onBounced(String? text) {
    if (text == null) return;
    _c.bounced.value = null;
    _input.text = _input.text.trim().isEmpty ? text : '$text\n${_input.text}';
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    if (_sendBusy) return;
    if (_c.needsGuidelines) {
      _sendBusy = true;
      final bool ok;
      try {
        ok = await _c.askGuidelines();
      } finally {
        _sendBusy = false;
      }
      if (!ok) return;
    }
    if (!mounted) return;
    _input.clear();
    final ok = await _c.send(text);
    if (!ok && _input.text.isEmpty) _input.text = text;
  }

  String get _peerName => _c.room.value?.peer?.name ?? _c.preflight.value?.peer.name ?? widget.name ?? '';

  String get _peerFirst {
    final n = _peerName.trim();
    final i = n.indexOf(' ');
    return i <= 0 ? n : n.substring(0, i);
  }

  SocialPerson? get _peer => _c.room.value?.peer ?? _c.preflight.value?.peer;

  @override
  Widget build(BuildContext context) => KitStatusBar(
        lightIcons: false,
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: ListingPalette.indigo.page,
          body: Obx(() {
            final view = _c.view.value;
            // Built here, not in the Builder: Obx only tracks the reads made inside its own builder.
            final body = _body(view);
            return Column(
              children: [
                SafeArea(bottom: false, child: _header()),
                ChatConnectionStrip(stalled: _c.syncStalled, onRetry: _c.retrySync),
                if (view == RoomView.ready && _c.isTrip) _tripSafety(),
                Expanded(
                  child: KeyboardShield(
                    child: Builder(builder: (c) => MediaQuery.removePadding(context: c, removeTop: true, child: body)),
                  ),
                ),
                if (view == RoomView.ready)
                  KeyboardDock(
                    safeArea: false,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [_pinnedSafety(), _bottom()]),
                  ),
              ],
            );
          }),
        ),
      );

  Widget _header() {
    final r = _c.room.value;
    if (r != null && r.isTrip || r == null && widget.tripId != null) {
      final trip = r?.trip;
      final title = trip?.title ?? '';
      final (art, tone) = SocialTripRoomRow.lookOf(trip);
      return ChatRoomHeader(
        key: const ValueKey('dm_room_header'),
        tone: _tone,
        initial: ChatLook3D.initialOf(title),
        name: title,
        subtitle: ChatStrings.members(trip?.memberCount ?? 0),
        subtitleLead: (trip != null && (trip.photoUrls.isNotEmpty || trip.initials.isNotEmpty)) ? SocialAvatarStack(key: const ValueKey('dm_trip_members'), photoUrls: trip.photoUrls, initials: trip.initials, size: 22) : null,
        leading: ChatRoomHeader.tripArt(key: const ValueKey('dm_trip_art'), art: art, gradient: tone.gradient),
        onBack: () => Get.back(),
        onTitleTap: trip == null ? null : () => OutingMembersSheet.show(context, trip.tripId),
        onMore: r == null ? null : _tripMenu,
        moreKey: const ValueKey('dm_room_more'),
      );
    }
    final subtitle = r != null ? SocialPersonRoomRow.subtitleOf(r) : (_peer?.homeCity ?? ChatStrings.newToYou);
    return ChatRoomHeader(
      key: const ValueKey('dm_room_header'),
      tone: _tone,
      initial: _peer?.initial.isNotEmpty == true ? _peer!.initial : ChatLook3D.initialOf(_peerName),
      name: SocialFormats.shortName(_peerName),
      avatarGradient: BuddyLook.avatarGradient(_peer?.userId ?? widget.userId ?? _peerName),
      subtitle: subtitle,
      onBack: () => Get.back(),
      onTitleTap: _peer == null ? null : () => SocialNav.openTraveller(_peer!.userId),
      onMore: _peer == null ? null : _directMenu,
      moreKey: const ValueKey('dm_room_more'),
      photoUrl: _peer?.photoUrl ?? widget.photoUrl,
    );
  }

  Widget _body(RoomView view) {
    switch (view) {
      case RoomView.loading:
        const widths = [180.0, 140.0, 220.0, 120.0];
        return ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: DS.insets(l: 18, t: 8, r: 18, b: 10),
          children: [for (var i = 0; i < widths.length; i++) ChatSkeletonBubble3D(width: widths[i], mine: i.isOdd)],
        );
      case RoomView.offline:
      case RoomView.failed:
        return ListView(children: [
          StateCard.error(title: view == RoomView.offline ? SocialStrings.offline : _failedTitle(), actionLabel: SocialStrings.retry, onAction: _c.open),
        ]);
      case RoomView.gone:
        return ListView(children: [
          ChatStateCard3D(tone: _tone, art: ListingArt.speechBalloon, title: widget.tripId != null ? ChatStrings.noTripChat(_c.outingKind) : SocialStrings.gone),
        ]);
      case RoomView.ready:
        return _messages();
    }
  }

  String _failedTitle() {
    final e = _c.loadError;
    return (e == null ? null : ErrorMessages.messageFor(e, kind: _c.outingKind, fallback: SocialStrings.failed)) ?? SocialStrings.failed;
  }

  List<_ThreadRow> _rows(List<ChatMessageModel> items, ChatRoomModel? r, int peerRead, bool trip) {
    final firstDay = items.isEmpty ? ChatStrings.today : _dayLabel(items.first.createdAt);
    final merged = firstDay == ChatStrings.today;
    final rows = <_ThreadRow>[
      if (_c.loadingOlder.value) _ThreadRow('dm_older', () => const LoadMoreFooter(loading: true)),
      _ThreadRow('dm_disappear', () => ChatSystemNote(merged ? ChatStrings.todayDisappear : ChatStrings.disappear)),
      if (r != null && r.isIncomingRequest) _ThreadRow('dm_receiver_info', () => _info(ChatStrings.receiverInfo(_peerFirst))),
    ];
    String? lastDay = merged ? firstDay : null;
    for (final m in items) {
      final day = _dayLabel(m.createdAt);
      final key = _msgKey(m);
      if (day != lastDay) {
        rows.add(_ThreadRow('day_$key', () => ChatSystemNote(day)));
        lastDay = day;
      }
      rows.add(_ThreadRow(key, () => _bubble(m, trip: trip, peerRead: peerRead)));
    }
    if (trip && !_c.hasOlder.value && !items.any((m) => !m.isSystem)) {
      rows.add(_ThreadRow(
        'dm_trip_empty',
        () => Padding(
          key: const ValueKey('dm_trip_empty'),
          padding: DS.gapInsets(t: 24),
          child: ChatQuietNote3D(art: ListingArt.speechBalloon, title: OutingStrings.chatQuiet(_c.outingKind), message: OutingStrings.sayHello),
        ),
      ));
    }
    return rows;
  }

  Widget _messages() {
    final rows = _rows(_c.messages.toList(), _c.room.value, _c.peerLastReadSeq.value, _c.isTrip);
    final n = rows.length;
    final at = {for (var i = 0; i < n; i++) rows[i].key: n - 1 - i};
    final list = ChatThreadFade(
      child: Align(
        alignment: Alignment.topCenter,
        child: ListView.builder(
        controller: _scroll,
        reverse: true,
        shrinkWrap: n <= _topAnchorRows,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: DS.insets(l: 18, t: 8, r: 18, b: 16) + EdgeInsets.only(bottom: _noticeShown ? DS.s(ChatNoticePanel3D.overhang) + DS.s(8) : 0),
        itemCount: n,
        findChildIndexCallback: (k) => k is ValueKey<String> ? at[k.value] : null,
        itemBuilder: (_, i) {
          final row = rows[n - 1 - i];
          return KeyedSubtree(key: ValueKey(row.key), child: row.build());
        },
      ),
      ),
    );
    return Stack(
      children: [
        Positioned.fill(child: list),
        Positioned(
          left: 0,
          right: 0,
          bottom: DS.s(8),
          child: Obx(() => _newBelow.value == 0
              ? const SizedBox.shrink()
              : Center(
                  child: GradientPillButton(
                    key: const ValueKey('dm_new_messages'),
                    tone: _tone,
                    label: ChatStrings.newMessages,
                    expand: false,
                    height: 36,
                    fontSize: _newPillFont,
                    onTap: () {
                      _newBelow.value = 0;
                      _toBottom();
                    },
                  ),
                )),
        ),
      ],
    );
  }

  Widget _tripSafety() => Padding(
        key: const ValueKey('dm_trip_safety'),
        padding: DS.gapInsets(l: 18, t: 8, r: 18, b: 4),
        child: const ChatSafetyNote3D(text: ChatStrings.groupSafetyLine, margin: EdgeInsets.zero, slim: true),
      );

  Widget _pinnedSafety() {
    final r = _c.room.value;
    if (_c.isTrip || r != null && !r.isRequest) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('dm_pinned_safety'),
      padding: DS.gapInsets(l: 18, r: 18, b: 10) + EdgeInsets.only(bottom: _noticeShown ? DS.s(ChatNoticePanel3D.overhang) : 0),
      child: ChatSafetyNote3D(text: ChatStrings.safety, margin: EdgeInsets.zero),
    );
  }

  static Color _senderInk(String seed) {
    final i = BuddyLook.avatarIndex(seed);
    if (i == 3) return BuddyLook.note[NoteToneColor.amber]!.$2;
    return BuddyLook.avatarGradients[i].last;
  }

  static String _dayLabel(DateTime? at) {
    if (at == null) return ChatStrings.today;
    final l = at.toLocal();
    final now = DateTime.now();
    final d = DateTime(l.year, l.month, l.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(d).inDays;
    if (diff <= 0) return ChatStrings.today;
    if (diff == 1) return ChatStrings.yesterday;
    return BuddyFormat.dayMonth(l);
  }

  static String? _timeOf(DateTime? at) {
    if (at == null) return null;
    final l = at.toLocal();
    return BuddyFormat.time12('${l.hour}:${l.minute}');
  }

  Widget _info(String text) => Container(
        margin: DS.gapInsets(t: 4, b: 4),
        padding: DS.insets(l: 16, t: 12, r: 16, b: 12),
        decoration: BoxDecoration(color: BuddyLook.note[NoteToneColor.indigo]!.$1, borderRadius: DS.circular(16)),
        child: Row(children: [
          Image.asset(ListingArt.speechBalloon, width: DS.s(34), height: DS.s(34)),
          Gap.h(12),
          Expanded(child: Text(text, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.body, letterSpacing: 0, height: 1.45))),
        ]),
      );

  Widget _bubble(ChatMessageModel m, {required bool trip, required int peerRead}) {
    if (m.isSystem) return ChatSystemNote(m.text, colors: BuddyLook.note[NoteToneColor.teal]);
    final mine = _c.isMine(m) || m.isLocal;
    final ticks = !mine || m.isLocal ? ChatTicks.none : (peerRead >= m.seq ? ChatTicks.read : ChatTicks.sent);
    final sender = trip && !mine && (m.senderName ?? '').isNotEmpty ? SocialFormats.shortName(m.senderName!) : null;
    Widget bubble = ChatBubble3D(
      tone: _tone,
      text: m.text,
      mine: mine,
      ticks: ticks,
      dimmed: m.sending,
      time: m.isLocal ? null : _timeOf(m.createdAt),
      sender: sender,
      senderColor: sender == null ? null : _senderInk(m.senderId ?? sender),
      onSenderTap: sender == null || (m.senderId ?? '').isEmpty ? null : () => SocialNav.openTraveller(m.senderId!),
      maxWidth: MediaQuery.sizeOf(context).width * 0.72,
      maskToken: m.masked ? ChatStrings.maskToken : null,
    );
    if (!mine) {
      bubble = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (d) => _messageMenu(m, d.globalPosition),
        child: bubble,
      );
    }
    return Padding(
      padding: DS.gapInsets(t: 4, b: 4),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          bubble,
          if (mine && m.masked)
            Padding(padding: DS.insets(t: 4, r: 4), child: Text(ChatStrings.masked, style: Ink3D.text(12, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0))),
          if (m.failed)
            Tap3D(
              key: ValueKey('dm_retry_${m.clientMessageId}'),
              onTap: () => _c.retry(m.clientMessageId ?? ''),
              label: ChatStrings.notSent,
              exclude: true,
              child: Padding(padding: DS.insets(t: 4, r: 4), child: Text(ChatStrings.notSent, style: Ink3D.text(12, FontWeight.w600, BuddyLook.dangerText, letterSpacing: 0))),
            ),
        ],
      ),
    );
  }

  void _messageMenu(ChatMessageModel m, Offset at) {
    final roomId = _c.currentRoomId;
    if (roomId == null || m.isLocal) return;
    showMenu3D(context, anchor: Rect.fromLTWH(at.dx, at.dy, 1, 1), items: [
      MenuItem3D(label: ChatStrings.reportMessage, art: ListingArt.warning, danger: true, onTap: () => _reportMessage(roomId, m.seq)),
    ]);
  }

  Future<void> _reportMessage(String roomId, int seq) async {
    final ok = await ReportMessageDialog.show(context, roomId: roomId, seq: seq);
    if (ok) AppToast.success(ChatStrings.reported);
  }

  Future<void> _deleteRequest() async {
    final ok = await BuddyConfirmBox.ask(context,
        art: ListingArt.memo, title: ChatStrings.deleteRequestTitle, body: ChatStrings.deleteRequestBody, confirmLabel: ChatStrings.delete, confirmKind: ConfirmKind.danger);
    if (!ok || !mounted) return;
    final r = await _c.deleteRoom();
    if (!mounted) return;
    if (r.isOk) {
      Get.back();
      AppToast.success(ChatStrings.deleted);
    } else {
      BuddyFeedback.writeFailed(r);
    }
  }

  Future<void> _report() async {
    final peer = _peer;
    if (peer == null) return;
    final out = await ReportDialog.show(context, person: peer.asBuddyPerson, contextName: BuddyContext.chat);
    if (out == ReportOutcome.reportedAndBlocked) _afterBlock();
  }

  Future<void> _block() async {
    final peer = _peer;
    if (peer == null) return;
    if (await BlockDialog.show(context, person: peer.asBuddyPerson, contextName: BuddyContext.chat)) _afterBlock();
  }

  void _afterBlock() {
    final id = _c.currentRoomId;
    if (id != null) RoomsController.maybe?.removeRoom(id);
    if (mounted) Get.back();
  }

  void _directMenu(Rect anchor) {
    final peer = _peer;
    if (peer == null) return;
    final incoming = _c.room.value?.isIncomingRequest ?? false;
    showMenu3D(context, anchor: anchor, width: 220, items: [
      MenuItem3D(label: ChatStrings.viewProfile, art: ListingArt.panda, onTap: () => SocialNav.openTraveller(peer.userId)),
      if (incoming) MenuItem3D(label: ChatStrings.delete, art: ListingArt.memo, danger: true, onTap: _deleteRequest),
      MenuItem3D(label: ChatStrings.reportName(peer.shortName), art: ListingArt.warning, danger: true, onTap: _report),
      MenuItem3D(label: ChatStrings.blockName(peer.shortName), art: ListingArt.locked, danger: true, onTap: _block),
    ]);
  }

  void _tripMenu(Rect anchor) {
    final trip = _c.room.value?.trip;
    final roomId = _c.currentRoomId;
    if (trip == null || roomId == null) return;
    final k = trip.outingKind;
    final left = _c.lock == RoomLock.left;
    final owner = trip.isOwner;
    final muted = _c.muted;
    showMenu3D(context, anchor: anchor, width: 222, items: [
      MenuItem3D(label: OutingStrings.safetyTips, icon: Icons.lightbulb_outline_rounded, onTap: () => SafetyGuidelinesSheet.showReadOnly(context)),
      MenuItem3D(label: OutingStrings.members, icon: Icons.group_rounded, onTap: () => OutingMembersSheet.show(context, trip.tripId)),
      if (owner && !_c.readOnlyShown) MenuItem3D(label: ChatStrings.whoCanSend, icon: Icons.campaign_outlined, onTap: _whoCanSend),
      if (owner) MenuItem3D(label: OutingStrings.bannedMembers, icon: Icons.block_rounded, onTap: () => SocialRoutes.openBanned(trip.tripId, k)),
      if (!owner && !left) MenuItem3D(label: OutingStrings.leaveItem(k), icon: Icons.logout_rounded, danger: true, onTap: () => _leave(trip.tripId, k)),
      if (!owner) MenuItem3D(label: OutingStrings.reportItem(k), icon: Icons.flag_outlined, danger: true, onTap: () => _reportOuting(trip.tripId, k)),
      if (!left)
        MenuItem3D(
          label: muted ? ChatStrings.unmuteNotifications : OutingStrings.muteNotifications,
          icon: muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
          onTap: () => _mute(!muted),
        ),
    ]);
  }

  Future<void> _mute(bool value) async {
    final f = await _c.setMuted(value);
    if (!mounted) return;
    if (f == null) {
      AppToast.success(value ? OutingStrings.notificationsMuted : OutingStrings.notificationsOn);
    } else {
      AppToast.error(f is OutingOffline ? OutingStrings.offlineAction : OutingStrings.failed);
    }
  }

  Future<void> _reportOuting(String tripId, OutingKind k) async {
    final out = await ReportOutingDialog.show(context, tripId: tripId, kind: k);
    if (!mounted || out == null) return;
    if (out == ReportOutcome.reportedAndBlocked) {
      _afterBlock();
    } else {
      AppToast.success(OutingStrings.reportThanks);
    }
  }

  Future<void> _whoCanSend() async {
    final cur = _c.room.value?.trip?.onlyOwnerSends ?? false;
    final pick = await WhoCanSendSheet.show(context, onlyOwner: cur, kind: _c.outingKind);
    if (pick == null || pick == cur || !mounted) return;
    final r = await _c.setSendMode(pick);
    if (r is! BuddyOk) BuddyFeedback.writeFailed(r);
  }

  Future<void> _leave(String tripId, OutingKind k) async {
    if (!await OutingPageMenu.confirmLeave(context, k)) return;
    final r = await OutingRepository.instance.leave(tripId);
    if (!mounted) return;
    switch (r) {
      case OutingOk<void>():
        SocialMeController.maybe?.invalidate();
        final id = _c.currentRoomId;
        if (id != null) RoomsController.maybe?.removeRoom(id);
        Get.back();
      case OutingErr<void>(:final failure):
        AppToast.error(failure is OutingOffline ? OutingStrings.offlineAction : OutingStrings.failed);
    }
  }

  String? get _noticeText {
    final p = _c.preflight.value;
    if (_c.cannotMessageNow.value || _c.room.value == null && p != null && !p.canMessage) return ChatStrings.cannotMessage;
    if (_c.lock == RoomLock.left) {
      if (!_c.isTrip) return ChatStrings.cannotMessage;
      final k = _c.outingKind;
      return switch (_c.room.value?.lockReason) {
        RoomLockReason.removed => ChatStrings.removedFromOuting(k),
        RoomLockReason.closed => ChatStrings.closedOuting(k),
        _ => ChatStrings.leftOuting(k),
      };
    }
    return null;
  }

  bool get _noticeShown => _noticeText != null;

  Widget _bottom() {
    final notice = _noticeText;
    if (notice != null) return ChatNoticePanel3D(key: const ValueKey('dm_notice'), tone: _tone, text: notice);
    final bar = _lockBottom();
    final keepComposer = bar == null || _input.text.isNotEmpty || _inputFocus.hasFocus;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (bar != null) KeyedSubtree(key: const ValueKey('dm_bar_slot'), child: bar),
        if (keepComposer) KeyedSubtree(key: const ValueKey('dm_composer_slot'), child: _composer(hint: ChatStrings.writeMessage)),
      ],
    );
  }

  Widget? _lockBottom() {
    if (_c.isTrip) {
      final bar = _tripBar();
      if (bar != null) return bar;
    }
    final lock = _c.lock;
    if (lock == RoomLock.awaitingReply || _c.plusLockShown && _c.waitsOnRequest) {
      return _lockBar(ChatStrings.awaitingTitle, ChatStrings.awaitingLine(_peerFirst), 'dm_lock_awaiting');
    }
    if (_c.plusLockShown) {
      return _lockBar(ChatStrings.freeMessageUsedTitle, ChatStrings.freeMessageUsedLine, 'dm_lock_plus', note: _c.dayTextUsed ? ChatStrings.freeMessageTodayLine : null);
    }
    if (lock == RoomLock.limit) {
      final free = _canUpgrade && !(SocialMeController.maybe?.plus.isPlus ?? false);
      return _lockBar(ChatStrings.limitTitle, ChatStrings.limitLine(_newChatsLimit(), free: free), 'dm_lock_limit');
    }
    return null;
  }

  /// Frames C4b, X5, L5: the one-line bar of a plan chat that takes no message from this person now.
  Widget? _tripBar() {
    if (_c.readOnlyShown) {
      return switch (_c.readOnlyCause.value) {
        ReadOnlyCause.ended => _cbar(OutingStrings.hasEnded(_c.outingKind), key: 'dm_bar_ended', icon: Icons.lock_rounded),
        ReadOnlyCause.lockedOwner => _barBox(const LockedChatBar(owner: true)),
        ReadOnlyCause.lockedMember => _barBox(const LockedChatBar(owner: false)),
        ReadOnlyCause.hidden => _cbar(OutingStrings.chatReadOnly, key: 'dm_bar_read_only', icon: Icons.lock_rounded),
        ReadOnlyCause.none => _cbar(ErrorMessages.chatReadOnly, key: 'dm_bar_read_only', icon: Icons.lock_rounded),
      };
    }
    if (_c.ownerOnlyShown) {
      return _cbar(ChatStrings.onlyOwnerSends(_c.room.value?.trip?.ownerName ?? ''), key: 'dm_owner_only', icon: Icons.chat_bubble_outline_rounded);
    }
    if (_c.plusLockShown) {
      final canUpgrade = SocialMeController.maybe?.itemLimits.canUpgrade ?? true;
      return _cbar(ChatStrings.freeMessageUsedTitle, key: 'dm_lock_plus', action: canUpgrade ? ChatStrings.chatMorePlus : null, onAction: _groupChatPlus);
    }
    return null;
  }

  Widget _barBox(Widget child) => Padding(
        padding: DS.insets(l: 16, r: 16, b: 12) + EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: child,
      );

  Widget _cbar(String text, {required String key, IconData? icon, String? action, VoidCallback? onAction}) => _barBox(
        Container(
          key: ValueKey(key),
          padding: DS.insets(l: 16, t: 13, r: action == null ? 16 : 10, b: 13),
          decoration: BoxDecoration(color: ChatBarLook.fill, borderRadius: DS.circular(16)),
          child: Row(
            children: [
              if (icon != null) ...[ExcludeSemantics(child: Icon(icon, size: DS.s(18), color: ChatBarLook.ink)), Gap.h(10)],
              Expanded(child: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w400, ChatBarLook.ink, letterSpacing: 0))),
              if (action != null) ...[
                Gap.h(8),
                Tap3D(
                  tapKey: const ValueKey('dm_chat_more_plus'),
                  onTap: onAction,
                  label: action,
                  exclude: true,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: DS.s(44)),
                    child: Center(
                      widthFactor: 1,
                      child: Container(
                        padding: DS.sym(h: 14, v: 6),
                        decoration: BoxDecoration(gradient: OutingLook.tone(_c.outingKind).gradient, borderRadius: DS.circular(16)),
                        child: Text(action, maxLines: 1, style: Ink3D.text(12.5, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );

  Future<void> _groupChatPlus() async {
    final f = OutingPlusRequired(403, PlusRequiredData.fromJson(const {'feature': 'groupChat', 'canUpgrade': true}));
    await OutingLimitPrompt.show(context, f);
    if (mounted) await _c.refreshLock();
  }

  int _newChatsLimit() => _c.newChats.limit;

  Widget _panel({required Widget child}) => Container(
        width: double.infinity,
        padding: DS.insets(l: 22, t: 18, r: 22, b: 18) + EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(24))), boxShadow: ChatLook3D.panel),
        child: child,
      );

  bool get _canUpgrade => SocialMeController.maybe?.me.value?.itemLimits.canUpgrade ?? true;

  Widget _lockBar(String title, String line, String key, {String button = ChatStrings.chatMorePlus, String? note}) {
    final canUpgrade = _canUpgrade;
    return _panel(
      child: Column(
        key: ValueKey(key),
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_rounded, size: DS.s(18), color: _tone.g2),
              Gap.h(8),
              Flexible(child: Text(title, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0))),
            ],
          ),
          if (note != null) ...[
            Gap.v(4),
            Text(note, key: const ValueKey('dm_lock_note'), textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0, height: 1.4)),
          ],
          Gap.v(4),
          Text(line, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0, height: 1.4)),
          if (canUpgrade) ...[
            Gap.v(12),
            GradientPillButton(
              key: const ValueKey('dm_chat_more_plus'),
              tone: ListingTone.cF,
              label: button,
              onTap: _openPlus,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openPlus() async {
    await Get.toNamed(AppRoutes.plansBilling);
    if (mounted) await _c.refreshLock();
  }

  static TextStyle get _composerStyle => Ink3D.text(14.5, FontWeight.w400, Ink3D.title, letterSpacing: 0);

  Widget _composer({required String hint}) {
    final canSend = _c.canSend;
    return Padding(
      padding: DS.insets(l: 13, t: 9, r: 13, b: 18) + EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: ListenableBuilder(
        listenable: Listenable.merge([_input, _inputFocus]),
        builder: (_, _) {
          final text = _input.text;
          final n = text.length;
          final live = canSend && text.trim().isNotEmpty;
          final outlined = canSend && (_inputFocus.hasFocus || text.isNotEmpty);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (n >= RoomController.maxLength - RoomController.counterFrom)
                Padding(
                  padding: DS.insets(r: 18, b: 4),
                  child: Text('$n/${RoomController.maxLength}',
                      key: const ValueKey('dm_counter'), style: Ink3D.text(12, FontWeight.w600, n >= RoomController.maxLength - RoomController.counterWarn ? BuddyLook.amberText : BuddyLook.greyText, letterSpacing: 0)),
                ),
              Container(
                key: const ValueKey('dm_capsule'),
                constraints: BoxConstraints(minHeight: DS.s(64)),
                alignment: Alignment.center,
                padding: DS.insets(l: 22, t: 6, r: 6, b: 6),
                decoration: BoxDecoration(
                  color: DesignColors.surface,
                  borderRadius: DS.circular(32),
                  border: Border.all(color: outlined ? _tone.g2 : _tone.g2.withValues(alpha: Alpha.none), width: 1.5),
                  boxShadow: ChatBarLook.capsule,
                ),
                child: LayoutBuilder(builder: (_, box) => Row(
                  // One line: the button is centred. Several lines: it stays at the bottom.
                  crossAxisAlignment: _manyLines(text, box.maxWidth - DS.s(49) - DS.s(10)) ? CrossAxisAlignment.end : CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: DS.s(49)),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          heightFactor: 1,
                          child: Padding(
                            padding: DS.sym(v: 6),
                            child: TextField(
                              key: const ValueKey('dm_composer'),
                              controller: _input,
                              focusNode: _inputFocus,
                              minLines: 1,
                              maxLines: 5,
                              textCapitalization: TextCapitalization.sentences,
                              inputFormatters: [...noEmojiInputFormatters, LengthLimitingTextInputFormatter(RoomController.maxLength)],
                              style: _composerStyle,
                              decoration: InputDecoration(
                                isCollapsed: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                hintText: hint,
                                hintMaxLines: 1,
                                hintStyle: Ink3D.text(14.5, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Gap.h(10),
                    Tap3D(
                      key: const ValueKey('dm_send'),
                      onTap: live ? _send : null,
                      label: ChatStrings.send,
                      exclude: true,
                      child: Opacity(
                        opacity: live ? Alpha.full : Alpha.v45,
                        child: Container(
                          width: DS.s(49),
                          height: DS.s(49),
                          decoration: BoxDecoration(shape: BoxShape.circle, gradient: _tone.gradient, boxShadow: live ? _tone.glow() : null),
                          child: Icon(Icons.send_rounded, size: DS.s(22), color: DesignColors.onPrimary),
                        ),
                      ),
                    ),
                  ],
                )),
              ),
            ],
          );
        },
      ),
    );
  }

  bool _manyLines(String text, double width) {
    if (text.isEmpty) return false;
    _painter
      ..text = TextSpan(text: text, style: _composerStyle)
      ..textScaler = MediaQuery.textScalerOf(context)
      ..layout(maxWidth: width > 0 ? width : 1);
    return _painter.computeLineMetrics().length > 1;
  }
}

/// Raw colours of the mock chat bar `.cbar` (frame C4b).
abstract final class ChatBarLook {
  static const Color fill = Color(0xFFEEF0F8);
  static const Color ink = Color(0xFF4A5A61);

  /// The soft blue shadow of the floating composer capsule.
  static List<BoxShadow> get capsule => DS.shadows(const [BoxShadow(color: Color(0x2E1E3A8A), offset: Offset(1.2, 3.3), blurRadius: 16)]);
}

class _ThreadRow {
  const _ThreadRow(this.key, this.build);

  final String key;
  final Widget Function() build;
}

/// A slim strip shown while the live chat link is down for more than [delay].
class ChatConnectionStrip extends StatefulWidget {
  const ChatConnectionStrip({super.key, this.state, this.delay = const Duration(seconds: 2), this.stalled, this.onRetry, this.topGap = 0});

  final double topGap;
  final Rx<HubLinkState>? state;
  final RxBool? stalled;
  final VoidCallback? onRetry;
  final Duration delay;

  @override
  State<ChatConnectionStrip> createState() => _ChatConnectionStripState();
}

class _ChatConnectionStripState extends State<ChatConnectionStrip> {
  late final Rx<HubLinkState> _rx = widget.state ?? HubLink.instance.stateRx;
  Worker? _worker;
  Worker? _stalledWorker;
  Timer? _timer;
  bool _show = false;

  @override
  void initState() {
    super.initState();
    _apply(_rx.value);
    _worker = ever<HubLinkState>(_rx, _apply);
    _stalledWorker = widget.stalled == null ? null : ever<bool>(widget.stalled!, (_) {
      if (mounted) setState(() {});
    });
  }

  void _apply(HubLinkState s) {
    if (s == HubLinkState.connected) {
      _timer?.cancel();
      _timer = null;
      if (_show && mounted) setState(() => _show = false);
      return;
    }
    if (_show) {
      if (mounted) setState(() {});
      return;
    }
    _timer ??= Timer(widget.delay, () {
      _timer = null;
      if (mounted && _rx.value != HubLinkState.connected) setState(() => _show = true);
    });
  }

  @override
  void dispose() {
    _worker?.dispose();
    _stalledWorker?.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Widget _gapped(Widget child) => widget.topGap > 0 ? Padding(padding: EdgeInsets.only(top: DS.gv(widget.topGap)), child: child) : child;

  @override
  Widget build(BuildContext context) {
    if (!_show && widget.stalled?.value == true && widget.onRetry != null) {
      return _gapped(Semantics(
        liveRegion: true,
        button: true,
        child: GestureDetector(
          key: const ValueKey('chat_sync_stalled_strip'),
          behavior: HitTestBehavior.opaque,
          onTap: widget.onRetry,
          child: Container(
            width: double.infinity,
            color: ChatBarLook.fill,
            padding: DS.sym(v: 4),
            child: Text(ChatStrings.syncStalled, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0)),
          ),
        ),
      ));
    }
    if (!_show) return const SizedBox.shrink();
    final text = _rx.value == HubLinkState.offline ? ChatStrings.waitingForNetwork : ChatStrings.connecting;
    return _gapped(Semantics(
      liveRegion: true,
      child: Container(
        key: const ValueKey('chat_connection_strip'),
        width: double.infinity,
        color: ChatBarLook.fill,
        padding: DS.sym(v: 4),
        child: Text(text, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w400, BuddyLook.greyText, letterSpacing: 0)),
      ),
    ));
  }
}
