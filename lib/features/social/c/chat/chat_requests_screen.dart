import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/app_insets.dart';
import '../../../../design/design.dart';
import '../../../../design/extra/ext_chat.dart';
import '../../../../widgets/centered_empty_line.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../shared/social_strings.dart';
import '../social_bindings_c.dart';
import 'chat_strings_outing.dart';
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

  static final ListingTone _tone = ListingTone.indigo;
  static final Color _page = ListingPalette.indigo.page;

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
          backgroundColor: _page,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                PageHeader3D(tone: _tone, title: ChatsStrings.requestsTitle, onBack: () => Get.back()),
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
          return _error(state == RoomsLoad.offline ? SocialStrings.offline : SocialStrings.failed);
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
              if (items.isEmpty) const CenteredEmptyLine(ChatsStrings.noRequests),
              if (items.isNotEmpty) ...[
                Padding(
                  padding: DS.gapInsets(l: 18, r: 18, b: 10),
                  child: Text(ChatStrings.requestCount(items.length),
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

  Widget _error(String title) => ListView(
        padding: EdgeInsets.fromLTRB(DS.s(30), MediaQuery.sizeOf(context).height * 0.2, DS.s(30), DS.s(24)),
        children: [
          Text(title, textAlign: TextAlign.center, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.35, letterSpacing: 0)),
          Gap.v(16),
          Center(child: GradientPillButton(tone: _tone, label: SocialStrings.retry, expand: false, height: 50, onTap: () => _rooms.load(RoomBucket.requests))),
        ],
      );
}
