import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../buddy/expenses/controllers/trip_expenses_controller.dart';
import '../../rides/page/ride_meet_sheet.dart';
import '../../social/shared/social_nav.dart';
import '../../trip/travel_find.dart';
import '../controllers/my_outings_controller.dart';
import '../controllers/outing_page_controller.dart';
import '../controllers/outing_places_controller.dart';
import '../list/outing_format.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_strings.dart';
import '../requests/join_cta.dart';
import 'outing_page_menu.dart';
import 'outing_page_rules.dart';
import 'outing_page_strings.dart';
import 'page_seams.dart';
import 'sections/add_to_trip_card.dart';
import 'sections/created_by_card.dart';
import 'sections/going_with_card.dart';
import 'sections/location_map_card.dart';
import 'sections/outing_cover.dart';
import 'sections/outing_fab.dart';
import 'sections/outing_facts_card.dart';
import 'sections/outing_places_card.dart';
import 'states/outing_page_states.dart';

/// ONE page for every plan, event and bike ride and every role (frames 10, 10b, 13, 16, E10, E11, X1-X5): cover, rounded sheet
/// with title, facts and Details, then the sections; sticky top bar and the Message group button over it.
class OutingPageScreen extends StatefulWidget {
  const OutingPageScreen({super.key, required this.tripId, this.openRequests = false, this.createController, this.mapBuilder});

  final String tripId;
  final bool openRequests;

  /// Tests inject a controller with a fake repository and hub.
  final OutingPageController Function()? createController;
  final WidgetBuilder? mapBuilder;

  static const Key scrollKey = ValueKey('outing_page_scroll');
  static const Key titleKey = ValueKey('outing_page_title');
  static const Key shareKey = ValueKey('outing_page_share');
  static const Key requestsKey = ValueKey('outing_page_requests');
  static const Key menuKey = ValueKey('outing_page_menu');
  static const Key reportKey = ValueKey('outing_page_report');
  static const Key ctaKey = ValueKey('outing_page_cta');

  @override
  State<OutingPageScreen> createState() => _OutingPageScreenState();
}

class _OutingPageScreenState extends State<OutingPageScreen> {
  late final OutingPageController c = OutingPageController.acquire(widget.tripId, create: widget.createController);
  final _scroll = ScrollController();
  final _solid = ValueNotifier<bool>(false);
  final _collapsed = ValueNotifier<bool>(false);
  final _barHeight = ValueNotifier<double>(0);
  final _fabLift = ValueNotifier<double>(0);
  final _requestsAnchor = GlobalKey();
  final _stack = GlobalKey();
  bool _liftScheduled = false;
  OutingPlacesController? _places;
  Worker? _pageWorker;
  Animation<double>? _covered;
  bool _requestsShown = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _collapsed.addListener(_scheduleLift);
    _barHeight.addListener(_scheduleLift);
    _pageWorker = ever<OutingPage?>(c.page, _onPage);
    final p = c.page.value;
    if (p != null) _onPage(p);
    c.load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final a = ModalRoute.of(context)?.secondaryAnimation;
    if (!identical(a, _covered)) {
      _covered?.removeStatusListener(_onCovered);
      _covered = a;
      a?.addStatusListener(_onCovered);
    }
  }

  void _onCovered(AnimationStatus s) => c.setVisible(s == AnimationStatus.dismissed);

  @override
  void dispose() {
    _covered?.removeStatusListener(_onCovered);
    _pageWorker?.dispose();
    _scroll.dispose();
    _solid.dispose();
    _collapsed.dispose();
    _barHeight.dispose();
    _fabLift.dispose();
    if (_places != null) unawaited(OutingPlacesController.release(widget.tripId));
    OutingPageController.release(widget.tripId);
    super.dispose();
  }

  void _onPage(OutingPage? p) {
    if (p == null) return;
    _scheduleLift();
    if (_places == null && p.member != null && !p.card.isEvent) {
      _places = OutingPlacesController.acquire(widget.tripId, kind: p.card.kind);
      unawaited(_places!.load());
    }
    if (widget.openRequests && !_requestsShown && p.isOwner && !c.offlineCopy.value) {
      _requestsShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRequests();
      });
    }
  }

  double _coverHeight(BuildContext context) => OutingLook.coverHeight(context);

  void _scheduleLift() {
    if (_liftScheduled) return;
    _liftScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _liftScheduled = false;
      if (mounted) _updateLift();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _updateLift() {
    final stack = _stack.currentContext?.findRenderObject();
    final row = _requestsAnchor.currentContext?.findRenderObject();
    if (stack is! RenderBox || row is! RenderBox || !row.attached || !row.hasSize) {
      _fabLift.value = 0;
      return;
    }
    final top = row.localToGlobal(Offset.zero, ancestor: stack).dy;
    final gap = DS.s(8);
    final fabBottom = stack.size.height - DS.s(22) - MediaQuery.paddingOf(context).bottom;
    final fabTop = fabBottom - (_collapsed.value ? DS.s(OutingLook.fabRound) : _barHeight.value);
    final covers = top < fabBottom + gap && top + row.size.height > fabTop - gap;
    _fabLift.value = covers ? fabBottom - top + gap : 0;
  }

  void _onScroll() {
    _scheduleLift();
    final o = _scroll.offset;
    final edge = _coverHeight(context) - DS.s(OutingLook.topBar);
    if (!_solid.value && o > edge + DS.s(8)) _solid.value = true;
    if (_solid.value && o < edge - DS.s(8)) _solid.value = false;
    final round = o > DS.s(24);
    if (_collapsed.value != round) _collapsed.value = round;
  }

  void _back() => Navigator.of(context).maybePop();

  Future<void> _openRequests() async {
    await PageSeams.pendingRequests(context, widget.tripId, c.card?.kind ?? OutingKind.plan);
    if (mounted) c.changed();
  }

  Future<void> _share(OutingPage p) async {
    final url = p.shareUrl;
    if (url != null && url.isNotEmpty) {
      await SharePlus.instance.share(ShareParams(text: OutingStrings.sharePage(p.card.kind, url)));
      return;
    }
    if (p.isOwner) await OutingNav.openInviteLink(widget.tripId, kind: p.card.kind);
  }

  Future<void> _menu(OutingPage p) => PageSeams.pageMenu(context, p, onChanged: c.changed, onGone: _gone);

  void _gone() {
    MyOutingsController.maybe?.removeLocal(widget.tripId);
    if (mounted) Navigator.of(context).maybePop();
  }

  void _offline() => AppToast.info(OutingStrings.offlineAction);

  Future<void> _members(OutingPage p) async {
    if (c.offlineCopy.value) return _offline();
    await PageSeams.members(context, p.card);
    if (mounted) c.changed();
  }

  VoidCallback? _membersTap(OutingPage p) => p.member == null ? null : () => _members(p);

  VoidCallback? _ownerTap(OutingPage p) {
    final o = p.card.owner;
    return p.isOwner || o.userId.isEmpty ? null : () => SocialNav.openTraveller(o.userId);
  }

  Future<void> _report(OutingPage p) => PageSeams.report(context, widget.tripId, p.card.kind, onBlocked: _gone);

  // Only the full size of the bar counts, so the spacer never changes while the button is collapsed.
  void _onBarSize(Size size) {
    if (mounted && !_collapsed.value && size.height != _barHeight.value) _barHeight.value = size.height;
  }

  bool _canEdit(OutingPage p) => p.isOwner && !p.card.isLocked && !p.card.isCompleted && !(p.member?.hidden ?? false);

  Future<void> _refresh() async {
    await Future.wait([c.load(force: true), if (_places != null) _places!.load(force: true)]);
  }

  List<Widget> _actions(OutingPage p, bool solid) {
    final offline = c.offlineCopy.value;
    final canShare = (p.shareUrl ?? '').isNotEmpty || p.isOwner;
    final canReport = !p.isOwner && OutingMenuRules.of(p.card, viewer: p.viewer).contains(OutingMenuItem.report);
    return [
      if (canShare)
        TopBarButton(key: OutingPageScreen.shareKey, icon: Icons.share_rounded, label: OutingStrings.share, solid: solid, onTap: offline ? _offline : () => _share(p)),
      if (p.isOwner)
        TopBarButton(
          key: OutingPageScreen.requestsKey,
          icon: Icons.assignment_turned_in_rounded,
          label: OutingPageStrings.requests,
          solid: solid,
          badge: p.waitingRequests,
          onTap: offline ? _offline : _openRequests,
        ),
      if (canReport)
        TopBarButton(
          key: OutingPageScreen.reportKey,
          icon: Icons.flag_outlined,
          label: OutingStrings.reportItem(p.card.kind),
          solid: solid,
          onTap: offline ? _offline : () => _report(p),
        ),
      TopBarButton(key: OutingPageScreen.menuKey, icon: Icons.more_vert_rounded, label: OutingPageStrings.moreOptions, solid: solid, onTap: offline ? _offline : () => _menu(p)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final cover = _coverHeight(context);
    return Scaffold(
      backgroundColor: DesignColors.brandTint,
      resizeToAvoidBottomInset: false,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
          child: Obx(() {
            final st = c.state.value;
            return switch (st) {
              OutingPageLoad.loading => Stack(children: [
                  OutingPageSkeleton(coverHeight: cover),
                  Positioned(left: 0, right: 0, top: 0, child: OutingTopBar(solid: _solid, actions: (_) => const [], onBack: _back)),
                ]),
              OutingPageLoad.notFound => SafeArea(
                  bottom: false,
                  child: OutingNotAvailable(kind: c.page.value?.card.kind ?? OutingKind.plan, removed: c.removed.value, onBack: _back),
                ),
              OutingPageLoad.offline || OutingPageLoad.failed => SafeArea(
                  child: Column(
                    children: [
                      FlowHeader(tone: OutingLook.plan, title: '', onBack: _back),
                      Expanded(
                        child: Center(
                          child: StateCard.error(
                            title: st == OutingPageLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
                            actionLabel: OutingStrings.retry,
                            onAction: () => c.load(force: true),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              OutingPageLoad.ready => _content(context, cover),
            };
          }),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, double cover) {
    final page = Stack(
      key: _stack,
      children: [
        RefreshIndicator(
          color: OutingLook.plan.g2,
          edgeOffset: MediaQuery.paddingOf(context).top + DS.s(54),
          onRefresh: _refresh,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (_) {
              _scheduleLift();
              return false;
            },
            child: CustomScrollView(
            key: OutingPageScreen.scrollKey,
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _HeaderSection(c: c, coverHeight: cover, onEditDates: _editDates, onDeleted: _gone, ownerTap: _ownerTap, membersTap: _membersTap),
              ),
              SliverPadding(
                padding: DS.insets(l: 18, r: 18),
                sliver: SliverList.list(
                  addAutomaticKeepAlives: false,
                  children: [
                    Obx(() => _live(c.page.value)),
                    Obx(() => _going(c.page.value)),
                    Obx(() => _eventRequests(c.page.value)),
                    Obx(() => _placesCard(c.page.value)),
                    Obx(() => _addToTrip(c.page.value)),
                    Obx(() => _location(c.page.value)),
                    Obx(() => _createdBy(c.page.value)),
                  ],
                ),
              ),
              SliverToBoxAdapter(
                child: ValueListenableBuilder<double>(
                  valueListenable: _barHeight,
                  builder: (context, bar, _) => SizedBox(height: math.max(DS.s(110), bar + DS.s(34)) + MediaQuery.paddingOf(context).bottom),
                ),
              ),
            ],
          ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Obx(() {
            final p = c.page.value;
            c.offlineCopy.value;
            return p == null ? const SizedBox.shrink() : OutingTopBar(solid: _solid, onBack: _back, actions: (solid) => _actions(p, solid));
          }),
        ),
        FabLift(
          lift: _fabLift,
          glide: () => _scroll.hasClients && _scroll.offset > 0,
          bottom: DS.s(22) + MediaQuery.paddingOf(context).bottom,
          child: _MeasureSize(
            onSize: _onBarSize,
            child: JoinCtaCollapse(collapsed: _collapsed, child: Obx(() => _bottom(c.page.value))),
          ),
        ),
      ],
    );
    return Column(
      children: [
        Obx(() => c.offlineCopy.value ? OutingOfflineStrip(kind: c.page.value?.card.kind ?? OutingKind.plan) : const SizedBox.shrink()),
        Expanded(child: Obx(() => MediaQuery.removePadding(context: context, removeTop: c.offlineCopy.value, child: page))),
      ],
    );
  }

  Future<void> _editDates() async {
    await OutingNav.openEdit(widget.tripId);
    if (mounted) c.changed();
  }

  // An ended plan keeps the expenses card in the same place (the server sends `money` only then).
  Widget _live(OutingPage? p) {
    if (p == null || p.member == null || p.card.isEvent) return const SizedBox.shrink();
    final money = p.member!.money;
    if (money != null) {
      final view = EndedMoneyView.of(money);
      return ExpensesEntryCard(tone: OutingLook.tone(p.card.kind), line: view.line, pill: view.pill, onOpen: () => _openMoney(view.target));
    }
    if (p.card.status != OutingStatus.live) return const SizedBox.shrink();
    final dates = OutingFormat.when(p.card.when);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LiveCard(title: p.card.title, dates: dates),
        ExpensesEntryCard(
          tone: OutingLook.tone(p.card.kind),
          hasExpenses: _hasExpenses(p),
          pill: p.isOwner ? null : OutingPageStrings.view,
          onOpen: () => _openMoney(MoneyTarget.expenses),
        ),
      ],
    );
  }

  Future<void> _openMoney(MoneyTarget target) => _travel(switch (target) {
        MoneyTarget.expenses => PageSeams.expenses(widget.tripId),
        MoneyTarget.settleUp => PageSeams.settleUp(widget.tripId),
        MoneyTarget.summary => PageSeams.moneySummary(widget.tripId),
      });

  // A loaded expenses controller is newer than the page payload (an expense added after the page loaded).
  bool? _hasExpenses(OutingPage p) {
    final e = TripExpensesController.maybeOf(widget.tripId);
    final l = e?.list.value;
    if (e != null && e.status.value == ExpenseLoad.ready && l != null) return !l.isEmpty;
    final count = p.member?.expenseCount;
    return count == null ? null : count > 0;
  }

  Widget _going(OutingPage? p) {
    if (p == null) return const SizedBox.shrink();
    final owner = _canEdit(p);
    final requests = p.isOwner && !c.offlineCopy.value;
    return GoingWithCard(
      page: p,
      onInvite: owner && !c.offlineCopy.value ? () => OutingNav.openInviteFriends(widget.tripId, kind: p.card.kind) : null,
      onMembers: _membersTap(p),
      onRequests: requests ? _openRequests : null,
      requestsAnchor: _requestsAnchor,
    );
  }

  Widget _eventRequests(OutingPage? p) {
    if (p == null || !p.card.isEvent || !p.isOwner || c.offlineCopy.value) return const SizedBox.shrink();
    return Padding(
      padding: DS.gapInsets(b: 14),
      child: KeyedSubtree(key: _requestsAnchor, child: RequestsRow(count: p.waitingRequests, onTap: _openRequests, standalone: true)),
    );
  }

  Widget _placesCard(OutingPage? p) {
    final places = _places;
    if (p == null || places == null || p.card.isEvent || p.member == null) return const SizedBox.shrink();
    return OutingPlacesCard(
      places: places,
      kind: p.card.kind,
      when: p.card.when,
      canEdit: _canEdit(p) && !c.offlineCopy.value,
      onAdd: () => OutingNav.openPlaces(widget.tripId),
      onDays: p.card.isRide ? null : () => OutingNav.openDays(widget.tripId),
    );
  }

  // A member arranges for themselves: nothing of the outing changes, so only its state can switch the rows off.
  bool _canArrange(OutingPage p) =>
      p.isOwner ? _canEdit(p) : !p.card.isLocked && !p.card.isReadOnly && !p.card.isCompleted && !(p.member?.hidden ?? false);

  Widget _addToTrip(OutingPage? p) {
    final offline = c.offlineCopy.value;
    if (p == null || !ArrangeRules.shown(p)) return const SizedBox.shrink();
    final rows = ArrangeRules.rows(p, staysOn: TravelFind.staysOn, taxiOn: TravelFind.taxiOn);
    if (rows.isEmpty) return const SizedBox.shrink();
    return AddToTripCard(
      outing: p.card,
      rows: rows,
      enabled: _canArrange(p) && !offline,
      onStay: () => _arrange(p, rows, stay: true),
      onTaxi: () => _arrange(p, rows, stay: false),
    );
  }

  Future<void> _arrange(OutingPage p, List<ArrangeRow> rows, {required bool stay}) {
    final target = rows.firstWhere((r) => r.stay == stay).target;
    return _travel(switch (target) {
      ArrangeTarget.stayFlow => PageSeams.stay(context, p.card),
      ArrangeTarget.taxiFlow => PageSeams.taxi(context, p.card),
      ArrangeTarget.findStay => PageSeams.findStay(p.card, p.point),
      ArrangeTarget.findTaxi => PageSeams.findTaxi(p.card, p.point),
    });
  }

  Future<void> _travel(Future<void> flow) async {
    await flow;
    if (mounted) c.changed();
  }

  Widget _location(OutingPage? p) {
    final point = p?.point ?? p?.meet?.point;
    if (p == null || point == null) return const SizedBox.shrink();
    return LocationMapCard(point: point, tone: OutingLook.tone(p.card.kind), mapBuilder: widget.mapBuilder);
  }

  Widget _createdBy(OutingPage? p) {
    if (p == null) return const SizedBox.shrink();
    return CreatedByCard(owner: p.card.owner, onOpen: _ownerTap(p));
  }

  Widget _bottom(OutingPage? p) {
    if (p == null) return const SizedBox.shrink();
    final o = p.card;
    final offline = c.offlineCopy.value;
    final member = p.viewer.role == OutingViewerRole.owner || p.viewer.role == OutingViewerRole.member;
    if (member) {
      final ended = o.isCompleted;
      return OutingFab(
        collapsed: _collapsed,
        collapsible: !ended,
        label: ended ? OutingStrings.hasEnded(o.kind) : OutingStrings.messageGroup,
        icon: ended ? Icons.lock_rounded : Icons.chat_bubble_rounded,
        tone: OutingLook.tone(o.kind),
        muted: ended || offline,
        onTap: offline ? _offline : () => SocialNav.openTripChat(widget.tripId),
      );
    }
    if (o.isCompleted || offline) return const SizedBox.shrink();
    return KeyedSubtree(key: OutingPageScreen.ctaKey, child: PageSeams.joinCta(p, c.changed));
  }
}

/// Cover + rounded sheet with the title, the locked / read-only banner, the facts card, Details and the ended note.
class _HeaderSection extends StatelessWidget {
  const _HeaderSection({
    required this.c,
    required this.coverHeight,
    required this.onEditDates,
    required this.onDeleted,
    required this.ownerTap,
    required this.membersTap,
  });

  final OutingPageController c;
  final double coverHeight;
  final VoidCallback onEditDates;
  final VoidCallback onDeleted;
  final VoidCallback? Function(OutingPage page) ownerTap;
  final VoidCallback? Function(OutingPage page) membersTap;

  @override
  Widget build(BuildContext context) => Obx(() {
        final p = c.page.value;
        if (p == null) return const SizedBox.shrink();
        final o = p.card;
        final blocked = o.isLocked || o.isReadOnly || (p.member?.hidden ?? false);
        final canDates = p.isOwner && !blocked && !o.isCompleted && !c.offlineCopy.value;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            OutingCover(kind: o.kind, height: coverHeight, cityKey: o.city.key, photoUrl: o.spotPhotoUrl),
            Container(
              margin: EdgeInsets.only(top: coverHeight - DS.s(28)),
              padding: DS.insets(l: 18, t: 26, r: 18),
              decoration: BoxDecoration(
                color: DesignColors.brandTint,
                borderRadius: DS.br(BorderRadius.vertical(top: Radius.circular(OutingLook.sheetRadius))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: DS.gapInsets(l: 4, t: 6, r: 4, b: 14),
                    child: Semantics(
                      header: true,
                      child: Text(o.title, key: OutingPageScreen.titleKey, style: Ink3D.text(26, FontWeight.w700, Ink3D.title, height: 1.15, letterSpacing: 0)),
                    ),
                  ),
                  if (blocked) Padding(padding: DS.gapInsets(b: 14), child: PageSeams.lockedPageBanner(o)),
                  OutingFactsCard(page: p, onEditDates: canDates ? onEditDates : null, onMeet: (m) => RideMeetSheet.show(context, m, event: p.card.isEvent)),
                  if (p.isOwner && o.isLocked) Padding(padding: DS.gapInsets(b: 14), child: PageSeams.lockedPageActions(o, onDeleted)),
                  OutingDetailsCard(text: p.about.trim()),
                  if (o.isCompleted) OutingEndedNote(kind: o.kind, endedOn: OutingFormat.endedOn(o.when)),
                ],
              ),
            ),
            Positioned(left: DS.s(20), top: coverHeight - DS.s(100), child: CreatorBadge(owner: o.owner, onTap: ownerTap(p))),
            Positioned(
              left: DS.s(20 + OutingLook.creatorAvatar + 10),
              top: coverHeight - DS.s(100),
              height: DS.s(OutingLook.creatorAvatar),
              child: CoverFaces(preview: p.goingPreview, goingCount: o.goingCount, onTap: membersTap(p)),
            ),
          ],
        );
      });
}

class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _MeasureBox(onSize);

  @override
  void updateRenderObject(BuildContext context, _MeasureBox renderObject) => renderObject.onSize = onSize;
}

class _MeasureBox extends RenderProxyBox {
  _MeasureBox(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    final now = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(now));
  }
}
