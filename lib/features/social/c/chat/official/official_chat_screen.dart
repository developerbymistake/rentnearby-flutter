import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../design/design.dart';
import '../../../../../utils/app_toast.dart';
import '../../../../../widgets/verified_tick.dart';
import '../../../../buddy/shared/buddy_format.dart';
import '../../../../outings/outing_strings.dart';
import '../../../shared/social_strings.dart';
import '../../widgets/chat_room_header.dart';
import '../chat_strings_outing.dart';
import '../rooms_controller.dart';
import 'official_chat_controller.dart';
import 'official_chat_models.dart';
import 'official_chat_strings.dart';
import 'official_chat_widgets.dart';

/// The Bakhli conversation: messages only, no composer and no bottom bar.
class OfficialChatScreen extends StatefulWidget {
  const OfficialChatScreen({super.key, this.controller});

  final OfficialChatController? controller;

  @override
  State<OfficialChatScreen> createState() => _OfficialChatScreenState();
}

class _OfficialChatScreenState extends State<OfficialChatScreen> {
  static final ListingTone _tone = ListingTone.indigo;
  final _scroll = ScrollController();
  late final OfficialChatController _c = widget.controller ?? _shared();
  bool _stuck = true;
  double _extentBeforeOlder = 0;

  static OfficialChatController _shared() =>
      OfficialChatController.maybe ??
      Get.put(OfficialChatController(), permanent: true);

  @override
  void initState() {
    super.initState();
    _c.screenOpened();
    _scroll.addListener(_onScroll);
    unawaited(_c.load());
    unawaited(_c.markRead());
  }

  @override
  void dispose() {
    _c.screenClosed();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    _stuck = p.pixels >= p.maxScrollExtent - DS.s(80);
    if (p.pixels <= DS.s(120) &&
        _c.hasMore.value &&
        !_c.loadingOlder.value &&
        !_c.olderFailed.value)
      _loadOlder();
  }

  void _loadOlder() {
    if (!_scroll.hasClients) return;
    _extentBeforeOlder = _scroll.position.maxScrollExtent;
    unawaited(
      _c.loadOlder().then(
        (_) => WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients)
            _scroll.jumpTo(
              _scroll.position.pixels +
                  _scroll.position.maxScrollExtent -
                  _extentBeforeOlder,
            );
        }),
      ),
    );
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients && _stuck)
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
  });

  void _menu(Rect anchor) {
    final muted = _c.muted.value;
    showMenu3D(
      context,
      anchor: anchor,
      width: 222,
      items: [
        MenuItem3D(
          label: muted
              ? ChatStrings.unmuteNotifications
              : OutingStrings.muteNotifications,
          icon: muted
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          onTap: () async {
            final ok = await _c.setMuted(!muted);
            if (!mounted) return;
            ok
                ? AppToast.success(
                    muted
                        ? OfficialChatStrings.unmuted
                        : OfficialChatStrings.muted,
                  )
                : AppToast.error(SocialStrings.failed);
          },
        ),
      ],
    );
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return;
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && mounted) AppToast.error(SocialStrings.failed);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ListingPalette.indigo.page,
    body: Column(
      children: [
        SafeArea(
          bottom: false,
          child: ChatRoomHeader(
            tone: _tone,
            initial: 'B',
            name: OfficialChatStrings.name,
            subtitle: OfficialChatStrings.subtitle,
            onBack: () => Get.back<void>(),
            onMore: _menu,
            leading: SizedBox.square(
              dimension: DS.s(ChatRoomHeader.avatar),
              child: const OfficialLogo(),
            ),
            nameTrailing: const VerifiedTick(
              size: 20,
              color: DesignColors.brandRoyal,
              semanticLabel: OfficialChatStrings.verifiedLabel,
            ),
          ),
        ),
        Expanded(child: Obx(_body)),
      ],
    ),
  );

  Widget _body() {
    final items = _c.messages.toList();
    switch (_c.state.value) {
      case RoomsLoad.idle || RoomsLoad.loading when items.isEmpty:
        return const Center(child: CircularProgressIndicator());
      case RoomsLoad.failed || RoomsLoad.offline when items.isEmpty:
        return ListView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            StateCard.error(
              title: _c.state.value == RoomsLoad.offline
                  ? SocialStrings.offline
                  : SocialStrings.failed,
              actionLabel: SocialStrings.retry,
              onAction: () => unawaited(_c.load()),
            ),
          ],
        );
      default:
        if (items.isEmpty)
          return Center(
            child: Text(
              OfficialChatStrings.empty,
              style: Ink3D.text(
                14,
                FontWeight.w500,
                Ink3D.grey,
                letterSpacing: 0,
              ),
            ),
          );
        _toEnd();
        return ListView(
          controller: _scroll,
          padding:
              DS.insets(l: 18, t: 8, r: 18, b: 16) +
              EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
          children: _rows(items),
        );
    }
  }

  List<Widget> _rows(List<OfficialMessage> items) {
    final w = MediaQuery.sizeOf(context).width * 0.8;
    final rows = <Widget>[];
    if (_c.olderFailed.value) {
      rows.add(
        Center(
          child: TextLink(
            label: SocialStrings.retry,
            tone: KitTone.brand,
            onTap: _loadOlder,
          ),
        ),
      );
    }
    String? day;
    for (final m in items) {
      final d = _dayLabel(m.createdAt);
      if (d != day) {
        rows.add(ChatSystemNote(d));
        day = d;
      }
      rows.add(
        Padding(
          key: ValueKey('official_${m.seq}'),
          padding: DS.gapInsets(t: 4, b: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ChatBubble3D(
                tone: _tone,
                text: m.body,
                mine: false,
                time: BuddyFormat.clockOf(m.createdAt),
                maxWidth: w,
              ),
              if ((m.linkUrl ?? '').isNotEmpty)
                Padding(
                  padding: DS.gapInsets(t: 6, l: 6),
                  child: TextLink(
                    label: OfficialChatStrings.openLink,
                    tone: KitTone.brand,
                    onTap: () => unawaited(_open(m.linkUrl!)),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return rows;
  }

  static String _dayLabel(DateTime? at) {
    if (at == null) return ChatStrings.today;
    final l = at.toLocal();
    final now = DateTime.now();
    final diff = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(l.year, l.month, l.day)).inDays;
    if (diff <= 0) return ChatStrings.today;
    return diff == 1 ? ChatStrings.yesterday : BuddyFormat.dayMonth(l);
  }
}
