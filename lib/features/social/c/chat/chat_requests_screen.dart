import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_insets.dart';
import '../../../../design/design.dart';
import '../../../../design/extra/ext_chat.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../shared/social_strings.dart';
import '../social_bindings_c.dart';
import '../social_strings_c.dart';
import '../widgets/icon_title_header.dart';
import 'chats_strings.dart';
import 'models/chat_models.dart';
import 'rooms_controller.dart';
import 'social_room_rows.dart';

class ChatRequestsScreen extends StatefulWidget {
  const ChatRequestsScreen({super.key, this.rooms});

  final RoomsController? rooms;

  @override
  State<ChatRequestsScreen> createState() => _ChatRequestsScreenState();
}

class _ChatRequestsScreenState extends State<ChatRequestsScreen> {
  late final RoomsController _rooms = widget.rooms ?? _shared();

  static RoomsController _shared() {
    SocialBindingsC.ensure();
    return Get.find<RoomsController>();
  }

  final _scroll = ScrollController();

  static final ListingTone _tone = ListingTone.forest;

  @override
  void initState() {
    super.initState();
    _rooms.load(RoomBucket.requests);
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - DS.s(200)) _rooms.loadMore(RoomBucket.requests);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => KitStatusBar(
        lightIcons: false,
        child: Scaffold(
          backgroundColor: ListingPalette.forest.page,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                IconTitleHeader(tone: _tone, title: ChatsStrings.requestsTitle, onBack: () => Get.back()),
                Gap.v(14),
                Expanded(child: _list()),
              ],
            ),
          ),
        ),
      );

  Widget _list() => Obx(() {
        final list = _rooms.requests;
        final state = list.state.value;
        final items = list.items.toList();
        if (items.isEmpty && (state == RoomsLoad.loading || state == RoomsLoad.idle)) {
          return ListView.builder(physics: const NeverScrollableScrollPhysics(), itemCount: 4, itemBuilder: (_, _) => const ChatThreadCard.skeleton());
        }
        if (items.isEmpty && (state == RoomsLoad.failed || state == RoomsLoad.offline)) {
          return ListView(physics: const NeverScrollableScrollPhysics(), children: [
            StateCard.error(
              title: state == RoomsLoad.offline ? SocialStrings.offline : SocialStrings.failed,
              actionLabel: SocialStrings.retry,
              onAction: () => _rooms.load(RoomBucket.requests),
            ),
          ]);
        }
        return RefreshIndicator(
          color: _tone.g2,
          backgroundColor: DesignColors.surface,
          onRefresh: () => _rooms.load(RoomBucket.requests),
          child: ListView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + AppInsets.bottomViewPadding(context)),
            children: [
              if (items.isEmpty)
                ChatStateCard3D(key: const ValueKey('chat_requests_empty'), tone: _tone, art: ListingArt.speechBalloon, title: SocialStringsC.noRequests)
              else ...[
                Padding(
                  padding: DS.gapInsets(l: 22, r: 22, b: 10),
                  child: Text(SocialStringsC.requestCount(items.length),
                      key: const ValueKey('chat_requests_count_line'), style: Ink3D.text(13, FontWeight.w600, BuddyLook.subText, letterSpacing: 0)),
                ),
                for (var i = 0; i < items.length; i++) EntranceOnce(key: ValueKey(items[i].roomId), index: i < 6 ? i : 6, child: SocialRequestRow(room: items[i])),
              ],
              if (list.loadingMore.value)
                Padding(
                  padding: DS.gapInsets(t: 16, b: 16),
                  child: Center(child: SizedBox(width: DS.s(24), height: DS.s(24), child: CircularProgressIndicator(strokeWidth: DS.s(3), color: _tone.g2))),
                ),
            ],
          ),
        );
      });
}
