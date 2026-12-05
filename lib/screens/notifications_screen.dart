import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/chat_kit.dart';
import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:bakhli/design/extra/ext_notifications.dart';
import '../config/app_insets.dart';
import '../config/error_messages.dart';
import '../config/app_routes.dart';
import '../config/app_tabs.dart';
import '../config/notification_types.dart';
import '../config/shell_kind.dart';
import '../config/notification_strings.dart';
import '../controllers/auth_controller.dart';
import '../controllers/notification_controller.dart';
import '../features/buddy/notices/controllers/notices_controller.dart';
import '../features/buddy/notices/controllers/outing_notices_controller.dart';
import '../features/buddy/notices/notice_copy.dart';
import '../features/buddy/notices/notice_strings.dart';
import '../features/buddy/notices/widgets/social_notice_row.dart';
import '../features/buddy/shared/buddy_format.dart';
import '../features/buddy/shared/buddy_look.dart';
import '../features/social/shared/social_strings.dart';
import '../features/outings/models/outing_inbox_models.dart';
import '../features/requests_inbox/requests_inbox_controller.dart';
import '../features/requests_inbox/requests_inbox_view.dart';
import '../features/buddy/notices/models/notice_models.dart';
import '../features/buddy/notices/widgets/inbox_feed.dart';
import '../features/buddy/notices/widgets/notice_row.dart' as notice_widget;
import '../features/owner_core/session/owner_notice_registry.dart';
import '../features/buddy/notices/widgets/inbox_flat_row.dart';
import '../config/notification_inbox_strings.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
import '../features/owner_core/plan/plan_expired_tap.dart';
import '../utils/app_date_format.dart';
import '../utils/app_toast.dart';
import '../utils/notification_visuals.dart';
import '../widgets/empty_section_line.dart';
import '../widgets/notification_off_banner.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

/// Traveller tabs of frame N1: All, Requests, Plans & Events.
enum NoticeChip { all, requests, plans }

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _ctrl = Get.find<NotificationController>();
  final _scrollCtrl = ScrollController();
  final _notices = NoticesController.maybe;
  final _unreadOnly = false.obs;
  final _chip = NoticeChip.all.obs;
  late final bool _traveller = Get.isRegistered<AuthController>() && Get.find<AuthController>().canUseTravellerFeatures;
  late final String _tag = 'notifications-${identityHashCode(this)}';
  OutingNoticesController? _allRows;
  OutingNoticesController? _planRows;
  RequestsInboxController? _requests;

  static const Key chipAllKey = ValueKey('notifications_chip_all');
  static const Key chipRequestsKey = ValueKey('notifications_chip_requests');
  static const Key chipPlansKey = ValueKey('notifications_chip_plans');

  @override
  void initState() {
    super.initState();
    _ctrl.loadNotifications(reset: true);
    if (_traveller) {
      _allRows = Get.put(OutingNoticesController(tab: NoticeTab.all), tag: '$_tag-all');
      _allRows!.refreshFirstPage();
    } else {
      _notices?.refreshFirstPage();
    }
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    if (_allRows != null) Get.delete<OutingNoticesController>(tag: '$_tag-all', force: true);
    if (_planRows != null) Get.delete<OutingNoticesController>(tag: '$_tag-plans', force: true);
    if (_requests != null) Get.delete<RequestsInboxController>(tag: '$_tag-requests', force: true);
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >= _scrollCtrl.position.maxScrollExtent - 200) {
      if (!_traveller) {
        _ctrl.loadMoreNotifications();
        _notices?.loadMore();
      } else if (_chip.value == NoticeChip.plans) {
        _planRows?.loadMore();
      } else {
        _ctrl.loadMoreNotifications();
        _allRows?.loadMore();
      }
    }
  }

  Future<void> _refresh() {
    if (!_traveller) return Future.wait([_ctrl.loadNotifications(reset: true), if (_notices != null) _notices.refreshFirstPage()]);
    if (_chip.value == NoticeChip.plans) return _planRows?.refreshFirstPage() ?? Future.value();
    return Future.wait([_ctrl.loadNotifications(reset: true), if (_allRows != null) _allRows!.refreshFirstPage()]);
  }

  void _pick(NoticeChip c) {
    if (_chip.value == c) return;
    _chip.value = c;
    if (c == NoticeChip.plans && _planRows == null) {
      _planRows = Get.put(OutingNoticesController(tab: NoticeTab.plans), tag: '$_tag-plans');
      _planRows!.refreshFirstPage();
    }
    if (c == NoticeChip.requests && _requests == null) {
      _requests = Get.put<RequestsInboxController>(RequestsInboxController(), tag: '$_tag-requests')..start();
    }
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
  }

  void _openRow(NoticeRow n, OutingNoticesController from) {
    if (!n.read && _ctrl.unreadCount.value > 0) _ctrl.unreadCount.value--;
    from.markRead(n.id);
    final view = NoticeCopy.ofRow(n);
    final live = AppRoutes.liveTarget(view?.route, view?.args);
    if (live == null) return;
    if (!Get.find<AuthController>().canOpenRoute(live.route)) {
      AppToast.info('This is no longer available.');
      return;
    }
    NotificationService.to.openActionRoute(live.route, live.args);
  }

  bool _clearing = false;

  Future<void> _confirmClear() async {
    final chip = _chip.value;
    if (_clearing || chip == NoticeChip.requests) return;
    final ok = await Dialog3D.show<bool>(
      context,
      builder: (ctx) => Dialog3D(
        tone: _tone,
        art: NotificationLook.bell,
        title: NotificationInboxStrings.clearAllTitle,
        body: NotificationInboxStrings.clearAllBody,
        secondaryLabel: NotificationInboxStrings.cancel,
        onSecondary: () => Navigator.of(ctx).pop(false),
        secondaryKey: clearCancelKey,
        primaryLabel: NotificationInboxStrings.clearAll,
        primaryDanger: true,
        primaryKey: clearConfirmKey,
        tight: true,
        onPrimary: () => Navigator.of(ctx).pop(true),
      ),
    );
    if (ok != true || !mounted) return;
    await _clear(chip);
  }

  Future<void> _clear(NoticeChip chip) async {
    _clearing = true;
    final all = chip == NoticeChip.all;
    final restores = <void Function()>[];
    final ok = await _ctrl.clearAll(
      tab: all ? NoticeClearTab.all : NoticeClearTab.plans,
      clearLocal: () {
        if (all && _allRows != null) restores.add(_allRows!.clearLocal());
        if (_planRows != null) restores.add(_planRows!.clearLocal());
      },
      restoreLocal: () {
        for (final r in restores) {
          r();
        }
      },
    );
    _clearing = false;
    if (!mounted) return;
    if (ok) {
      if (!all) _allRows?.refreshFirstPage();
      AppToast.success(NotificationInboxStrings.cleared);
    } else {
      _toastWrite(SocialStrings.failed);
    }
  }

  static const Key clearConfirmKey = ValueKey('notifications_clear_confirm');
  static const Key clearCancelKey = ValueKey('notifications_clear_cancel');
  static const Key blankKey = ValueKey('notifications_blank');

  Future<void> _markAll() async {
    if (!await _ctrl.markAllRead()) {
      _toastWrite(ErrorMessages.couldNotMarkRead);
      return;
    }
    _allRows?.markAllReadLocal();
    _planRows?.markAllReadLocal();
  }

  void _toastWrite(String own) {
    final e = AppError.of(_ctrl.writeError ?? Object());
    final line = switch (e.kind) {
      ErrorKind.signedOut => null,
      ErrorKind.offline => ErrorMessages.offline,
      ErrorKind.slow => ErrorMessages.slow,
      _ => own,
    };
    if (line != null) AppToast.error(line);
  }

  String _loadFailedBody(OutingNoticesController? rows) {
    final offline = (rows?.offline.value ?? false) || _ctrl.loadFailed.value && AppError.of(_ctrl.loadError ?? Object()).kind == ErrorKind.offline;
    return offline ? NotificationStrings.loadFailedBody : ErrorMessages.couldNotLoadNotifications;
  }

  void _openNotice(Notice n) {
    if (!n.isRead && _ctrl.unreadCount.value > 0) _ctrl.unreadCount.value--;
    _notices?.markRead(n.id);
    final view = OwnerNoticeRegistry.viewOf(n);
    final live = AppRoutes.liveTarget(view?.route, view?.args);
    if (live == null) return;
    if (!Get.find<AuthController>().canOpenRoute(live.route)) {
      AppToast.info('This is no longer available.');
      return;
    }
    NotificationService.to.openActionRoute(live.route, live.args);
  }

  static bool _isRoleRejected(NotificationModel n) =>
      n.type == NotificationTypeKeys.roleRequestRejected || n.type == NotificationTypeKeys.roleRequestRejectedWire;

  /// Null = a tap would do nothing, so the row shows no press effect.
  VoidCallback? _tapOf(NotificationModel n) {
    if (!n.isRead || PlanExpiredTap.handles(n.type)) return () => _openNotification(n);
    if (_isRoleRejected(n)) return _canChangeRole ? () => _openNotification(n) : null;
    final live = AppRoutes.liveTarget(n.actionRoute, n.actionArguments);
    return live == null || live.route == AppRoutes.notifications ? null : () => _openNotification(n);
  }

  bool get _canChangeRole {
    if (!Get.isRegistered<AuthController>()) return false;
    final auth = Get.find<AuthController>();
    return !auth.roleChangeLocked && auth.canOpenRoute(AppRoutes.roleChange);
  }

  void _openNotification(NotificationModel n) {
    _ctrl.markRead(n.id);
    if (PlanExpiredTap.handles(n.type)) {
      PlanExpiredTap.open();
      return;
    }
    if (_isRoleRejected(n)) {
      if (_canChangeRole) Get.toNamed(AppRoutes.roleChange);
      return;
    }
    final live = AppRoutes.liveTarget(n.actionRoute, n.actionArguments);
    if (live == null || live.route == AppRoutes.notifications) return;
    if (!Get.find<AuthController>().canOpenRoute(live.route)) {
      AppToast.info('This is no longer available.');
      return;
    }
    if (ShellState.isOwner && NotificationTypeKeys.opensOwnerHome.contains(n.type)) {
      Get.find<AuthController>().openTab(AppTabs.home);
      return;
    }
    NotificationService.to.openActionRoute(live.route, live.args);
  }

  static final ListingTone _tone = ListingTone.indigo;

  static bool _isUnread(InboxItem i) => _isUnreadItem(i);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ListingPalette.indigo.page,
      body: SafeArea(
        bottom: false,
        child: Obx(() {
          final loading = _ctrl.isLoading.value;
          final loadingMore = _ctrl.isLoadingMore.value;
          final oldHasMore = _ctrl.hasMoreNotifications.value;
          final noticeList = _notices?.notices.toList() ?? const <Notice>[];
          final noticesHasMore = _notices?.nextCursor.value != null;
          final loadingMore2 = _notices?.isLoadingMore.value ?? false;
          final hasMore = oldHasMore || noticesHasMore;
          final all = InboxFeed.merge(_ctrl.notifications.toList(), noticeList, oldHasMore: oldHasMore, noticesHasMore: noticesHasMore);
          final unreadCount = all.where(_isUnread).length;
          final anyUnread = unreadCount > 0 || _ctrl.unreadCount.value > 0;
          final onlyUnread = _unreadOnly.value;
          final items = onlyUnread ? all.where(_isUnread).toList() : all;
          final canSettings = Get.isRegistered<AuthController>() && Get.find<AuthController>().canUseTravellerFeatures;
          if (_traveller) return _travellerBody(canSettings);
          return Column(
            children: [
              _NotificationsHeader(
                tone: _tone,
                showSettings: canSettings,
                showMenu: anyUnread,
                onBack: () => Get.back(),
                onSettings: () => Get.toNamed(AppRoutes.notificationSettings),
                onMarkAll: _ctrl.markAllRead,
              ),
              if (all.isNotEmpty)
                _FilterChips(
                  unreadOnly: onlyUnread,
                  unreadCount: unreadCount,
                  onAll: () => _unreadOnly.value = false,
                  onUnread: () => _unreadOnly.value = true,
                ),
              Expanded(child: _body(loading && all.isEmpty, items, all.isEmpty, hasMore || loadingMore || loadingMore2)),
            ],
          );
        }),
      ),
    );
  }

  Widget _travellerBody(bool canSettings) {
    final chip = _chip.value;
    final all = _allRows!;
    final plans = _planRows;
    final rows = all.rows.toList();
    final oldHasMore = _ctrl.hasMoreNotifications.value;
    final merged = [
      for (final i in InboxFeed.mergeRows(_ctrl.notifications.toList(), rows, oldHasMore: oldHasMore, rowsHasMore: all.hasMore))
        if (i is! OutingNoticeItem || _drawable(i.row)) i,
    ];
    final anyUnread = _ctrl.unreadCount.value > 0 || merged.any(_isUnreadItem);
    final planRows = [for (final r in plans?.rows ?? const <NoticeRow>[]) if (_drawable(r)) r];
    final Widget body = switch (chip) {
      NoticeChip.requests => RequestsInboxView(controller: _requests!, bottomPadding: DS.s(20) + AppInsets.bottomViewPadding(context)),
      NoticeChip.all => _rowsBody(
          shimmer: (_ctrl.isLoading.value || all.loading.value) && merged.isEmpty,
          failed: merged.isEmpty && (_ctrl.loadFailed.value || all.failed.value),
          items: merged,
          more: oldHasMore || all.hasMore || all.loadingMore.value || _ctrl.isLoadingMore.value,
          from: all,
        ),
      NoticeChip.plans => _rowsBody(
          shimmer: plans == null || plans.loading.value && planRows.isEmpty,
          failed: plans != null && planRows.isEmpty && plans.failed.value,
          items: [for (final r in planRows) OutingNoticeItem(r)],
          more: (plans?.hasMore ?? false) || (plans?.loadingMore.value ?? false),
          from: plans,
        ),
    };
    return Column(
      children: [
        _NotificationsHeader(
          tone: _tone,
          showSettings: canSettings,
          showMenu: anyUnread && chip != NoticeChip.requests,
          onBack: () => Get.back(),
          onSettings: () => Get.toNamed(AppRoutes.notificationSettings),
          onMarkAll: _markAll,
        ),
        const NotificationOffBanner(body: NotificationOffBanner.travellerBody),
        _TravellerChips(chip: chip, onPick: _pick),
        if (switch (chip) {
          NoticeChip.all => merged.isNotEmpty,
          NoticeChip.plans => planRows.isNotEmpty,
          NoticeChip.requests => false,
        })
          _ClearAllLink(onTap: _confirmClear),
        Expanded(child: body),
      ],
    );
  }

  static bool _drawable(NoticeRow r) => NoticeCopy.ofRow(r) != null;

  static bool _isUnreadItem(InboxItem i) => switch (i) {
        OldRowItem(row: final n) => !n.isRead,
        NoticeItem(notice: final n) => !n.isRead,
        OutingNoticeItem(row: final n) => !n.read,
      };

  Widget _rowsBody({
    required bool shimmer,
    required bool failed,
    required List<InboxItem> items,
    required bool more,
    required OutingNoticesController? from,
  }) {
    if (shimmer) return _buildShimmer();
    if (failed) {
      return _centred(StateCard3D(
        tone: ListingTone.cC,
        art: TravelIcon.route,
        title: NotificationStrings.loadFailedTitle,
        message: _loadFailedBody(from),
        actionLabel: NotificationStrings.retry,
        onAction: _refresh,
        layout: StateLayout.tall,
        actionBelow: true,
      ));
    }
    if (items.isEmpty) return _buildEmpty(NotificationInboxStrings.empty);
    final cells = groupByDay<InboxItem>(items, (n) => n.time);
    return RefreshIndicator(
      color: _tone.g2,
      backgroundColor: DesignColors.surface,
      displacement: DS.s(30),
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        padding: EdgeInsets.only(bottom: DS.s(20) + AppInsets.bottomViewPadding(context)),
        itemCount: cells.length + (more ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == cells.length) return const NotificationMoreSpinner();
          final cell = cells[i];
          return switch (cell) {
            DayHeaderCell<InboxItem>() => DayLabel3D(cell.label),
            DayItemCell<InboxItem>(item: final item) => EntranceOnce(
                key: ValueKey(item.key),
                index: i,
                child: switch (item) {
                  OldRowItem(row: final n) => _NotificationRow(notification: n, dateText: AppDateFormat.time(n.createdAt), onTap: _tapOf(n)),
                  NoticeItem(notice: final n) => notice_widget.NoticeRow(notice: n, onTap: () => _openNotice(n)),
                  OutingNoticeItem(row: final n) => _OutingNoticeRow(row: n, onTap: from == null ? null : () => _openRow(n, from)),
                },
              ),
          };
        },
      ),
    );
  }

  Widget _body(bool shimmer, List<InboxItem> items, bool noneAtAll, bool more) {
    if (shimmer) return _buildShimmer();
    if (noneAtAll && _ctrl.loadFailed.value) {
      return _centred(StateCard3D(
        tone: ListingTone.cC,
        art: TravelIcon.route,
        title: NotificationStrings.loadFailedTitle,
        message: _loadFailedBody(null),
        actionLabel: NotificationStrings.retry,
        onAction: _refresh,
        layout: StateLayout.tall,
        actionBelow: true,
      ));
    }
    if (items.isEmpty) return _buildEmpty(noneAtAll ? NotificationInboxStrings.empty : NotificationInboxStrings.emptyUnread);

    final cells = groupByDay<InboxItem>(items, (n) => n.time);
    return RefreshIndicator(
      color: _tone.g2,
      backgroundColor: DesignColors.surface,
      displacement: DS.s(30),
      onRefresh: _refresh,
      child: ListView.builder(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
        padding: EdgeInsets.only(bottom: DS.s(20) + AppInsets.bottomViewPadding(context)),
        itemCount: cells.length + (more ? 1 : 0),
        itemBuilder: (_, i) {
          if (i == cells.length) return const NotificationMoreSpinner();
          final cell = cells[i];
          return switch (cell) {
            DayHeaderCell<InboxItem>() => DayLabel3D(cell.label),
            DayItemCell<InboxItem>(item: final item) => EntranceOnce(
                key: ValueKey(item.key),
                index: i,
                child: switch (item) {
                  OldRowItem(row: final n) => _NotificationRow(
                      notification: n,
                      dateText: AppDateFormat.time(n.createdAt),
                      onTap: _tapOf(n),
                    ),
                  NoticeItem(notice: final n) => notice_widget.NoticeRow(notice: n, onTap: () => _openNotice(n)),
                  OutingNoticeItem(row: final n) => _OutingNoticeRow(row: n, onTap: null),
                },
              ),
          };
        },
      ),
    );
  }

  Widget _centred(Widget child) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: EdgeInsets.only(bottom: DS.s(20) + AppInsets.bottomViewPadding(context)),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - DS.s(20) - AppInsets.bottomViewPadding(context)),
            child: Center(child: child),
          ),
        ),
      );

  Widget _buildEmpty(String line) => RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(key: blankKey, physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()), children: [EmptySectionLine(line)]),
      );

  Widget _buildShimmer() => ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        itemCount: 6,
        itemBuilder: (_, i) => i == 0 ? const NotificationDaySkeleton() : const NotificationCardSkeleton(),
      );
}

class _NotificationRow extends StatelessWidget {
  final NotificationModel notification;
  final String dateText;
  final VoidCallback? onTap;

  const _NotificationRow({required this.notification, required this.dateText, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final kind = NotificationVisuals.kind(notification.type, notification.title);
    final route = notification.actionRoute;
    final tag = NotificationVisuals.listingKind(route, type: notification.type);
    final owner = NotificationVisuals.levelLook(notification.type, route, '${notification.title} ${notification.body}') ?? NotificationVisuals.ownerLook(notification.type, route);
    final tone = owner?.tone ?? NotificationTone.of(kind.name);
    final icon = switch (kind) {
      NotificationKind.approved => Icons.check_circle_rounded,
      NotificationKind.rejected => Icons.cancel_rounded,
      NotificationKind.takedown => Icons.flag_rounded,
      NotificationKind.other => InboxGlyphs.of(tag),
    };
    return InboxFlatRow(
      leading: InboxGlyph(icon: icon, tone: tone),
      line: [TextSpan(text: notification.title, style: InboxFlatRow.strong)],
      body: notification.body,
      time: dateText,
      tag: tag,
      tagTone: tone,
      isRead: notification.isRead,
      semanticLabel: notification.body.isEmpty ? notification.title : '${notification.title}. ${notification.body}',
      onTap: onTap,
    );
  }
}

class _NotificationsHeader extends StatelessWidget {
  const _NotificationsHeader({
    required this.tone,
    required this.showSettings,
    required this.showMenu,
    required this.onBack,
    required this.onSettings,
    required this.onMarkAll,
  });

  final ListingTone tone;
  final bool showSettings;
  final bool showMenu;
  final VoidCallback onBack;
  final VoidCallback onSettings;
  final VoidCallback onMarkAll;

  static const Key settingsKey = ValueKey('notifications_settings');
  static const Key menuKey = ValueKey('notifications_menu');
  static const Key markAllKey = ValueKey('notifications_mark_all');

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    const size = HeaderButton3D.size;
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(18), DS.gv(6)),
      child: SizedBox(
        height: size,
        child: Row(
          children: [
            ChatRoundButton3D(icon: Icons.chevron_left_rounded, onTap: onBack, tooltip: 'Back', tone: tone, size: size, scaled: false),
            Gap.h(12),
            Expanded(
              child: Semantics(
                header: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(NotificationInboxStrings.title, maxLines: 1, softWrap: false, style: Ink3D.text(narrow ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2)),
                ),
              ),
            ),
            if (showSettings) ...[
              Gap.h(10),
              Tooltip(
                key: settingsKey,
                message: NotificationInboxStrings.settings,
                excludeFromSemantics: true,
                child: RoundIconButton3D(asset: ListingArt.gear, tint: ListingPalette.coral.g1, onTap: onSettings, semanticsLabel: NotificationInboxStrings.settings, size: size, scaled: false),
              ),
            ],
            if (showMenu) ...[
              Gap.h(10),
              PopupMenuButton<int>(
                key: menuKey,
                tooltip: NotificationInboxStrings.moreOptions,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: DS.circular(12)),
                color: DesignColors.surface,
                onSelected: (_) => onMarkAll(),
                itemBuilder: (_) => [
                  PopupMenuItem<int>(
                    key: markAllKey,
                    value: 0,
                    child: Text(NotificationInboxStrings.markAllRead, style: Ink3D.text(13, FontWeight.w600, Ink3D.title)),
                  ),
                ],
                child: IgnorePointer(child: ChatRoundButton3D(icon: Icons.more_vert_rounded, onTap: () {}, tooltip: '', tone: tone, size: size, scaled: false)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ClearAllLink extends StatelessWidget {
  const _ClearAllLink({required this.onTap});

  final VoidCallback onTap;

  static const Key clearKey = ValueKey('notifications_clear_all');

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: DS.sym(h: 18),
          child: Tap3D(
            tapKey: clearKey,
            onTap: onTap,
            label: NotificationInboxStrings.clearAll,
            exclude: true,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.clear_all_rounded, size: DS.s(18), color: BuddyLook.greyText),
                  Gap.h(4),
                  Text(NotificationInboxStrings.clearAll, maxLines: 1, softWrap: false, style: Ink3D.text(13, FontWeight.w600, BuddyLook.greyText)),
                ],
              ),
            ),
          ),
        ),
      );
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.unreadOnly, required this.unreadCount, required this.onAll, required this.onUnread});

  final bool unreadOnly;
  final int unreadCount;
  final VoidCallback onAll;
  final VoidCallback onUnread;

  static const Key allKey = ValueKey('notifications_chip_all');
  static const Key unreadKey = ValueKey('notifications_chip_unread');

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(14), DS.gv(6), DS.s(14), DS.gv(4)),
      child: Row(
        children: [
          KitChoiceChip(key: allKey, label: NotificationInboxStrings.all, selected: !unreadOnly, onTap: onAll),
          Gap.h(8),
          KitChoiceChip(key: unreadKey, label: NotificationInboxStrings.unread(unreadCount), selected: unreadOnly, onTap: onUnread),
        ],
      ),
    );
  }
}

/// One traveller notice row (`NoticeRowDto`), drawn with the existing notice cards.
class _OutingNoticeRow extends StatelessWidget {
  const _OutingNoticeRow({required this.row, required this.onTap});

  final NoticeRow row;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final view = NoticeCopy.ofRow(row);
    if (view == null) return const SizedBox.shrink();
    final onTap = row.read && view.route == null ? null : this.onTap;
    final time = BuddyFormat.ago(row.createdAt);
    if (view.social) return SocialNoticeCard(view: view, time: time, isRead: row.read, onTap: onTap);
    return notice_widget.NoticeCard(view: view, time: time, isRead: row.read, onTap: onTap);
  }
}

/// Frame N1 chips: All / Requests / Plans & Events (they scroll sideways at large text).
class _TravellerChips extends StatelessWidget {
  const _TravellerChips({required this.chip, required this.onPick});

  final NoticeChip chip;
  final ValueChanged<NoticeChip> onPick;

  static const IconData chipAllIcon = Icons.notifications_rounded;
  static const IconData chipRequestsIcon = Icons.person_add_alt_1_rounded;
  static const IconData chipPlansIcon = Icons.calendar_month_rounded;

  @override
  Widget build(BuildContext context) {
    Widget one(NoticeChip c, String label, Key key, IconData icon) => KitChoiceChip(
          key: key,
          label: label,
          selected: chip == c,
          icon: Icon(icon, size: DS.s(16), color: chip == c ? DesignColors.onPrimary : DesignColors.textPrimary),
          onTap: () => onPick(c),
        );
    return Align(
      alignment: Alignment.centerLeft,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.fromLTRB(DS.s(14), DS.gv(6), DS.s(14), DS.gv(4)),
        child: Row(
          children: [
            one(NoticeChip.all, NoticeStrings.chipAll, _NotificationsScreenState.chipAllKey, chipAllIcon),
            Gap.h(8),
            one(NoticeChip.requests, NoticeStrings.chipRequests, _NotificationsScreenState.chipRequestsKey, chipRequestsIcon),
            Gap.h(8),
            one(NoticeChip.plans, NoticeStrings.chipPlans, _NotificationsScreenState.chipPlansKey, chipPlansIcon),
          ],
        ),
      ),
    );
  }
}
