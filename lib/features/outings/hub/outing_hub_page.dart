import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../design/extra/tone_segment_control.dart';
import '../../../widgets/empty_section_line.dart';
import '../../plan_limits/locked_items_banner.dart';
import '../../trip/trip_strings_hub.dart';
import '../../trip/widgets/hub/hub_art.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import '../controllers/my_outings_controller.dart';
import '../list/outing_cards.dart';
import '../list/outing_cover_card.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_strings.dart';
import '../page/page_seams.dart';
import '../../rides/ride_strings.dart';

/// Plans, Events and Rides hub: plain header, start card, strip, locked banner, manage block of one kind.
class OutingHubPage extends StatefulWidget {
  const OutingHubPage({super.key, required this.kind, this.controller});

  final OutingKind kind;
  final MyOutingsController? controller;

  static const Key startCardKey = ValueKey('hub_start_card');
  static const Key blockKey = ValueKey('hub_your_block');
  static const Key tabsKey = ValueKey('hub_tabs');
  static const Key loadingKey = ValueKey('hub_loading');
  static const Key errorKey = ValueKey('hub_error');
  static const Key offlineKey = ValueKey('hub_offline');
  static const Key datesSetKey = ValueKey('hub_dates_set');
  static const Key datesOpenKey = ValueKey('hub_dates_open');

  static Key cardKey(String tripId) => ValueKey('hub_outing_$tripId');

  static Widget Function(OutingKind kind) lockedBanner = (k) => LockedItemsBanner(kind: k);

  @override
  State<OutingHubPage> createState() => _OutingHubPageState();
}

class _OutingHubPageState extends State<OutingHubPage> {
  late final MyOutingsController _c = widget.controller ?? MyOutingsController.to;
  final _scroll = ScrollController();
  MyOutingsTab? _picked;
  MyOutingsTab _shown = MyOutingsTab.mine;
  bool _opening = false;

  static const _tabs = [MyOutingsTab.mine, MyOutingsTab.joined, MyOutingsTab.past];

  OutingKind get _kind => widget.kind;
  bool get _event => _kind == OutingKind.event;
  bool get _ride => _kind == OutingKind.ride;

  // The ride page is drawn blue like the plans page (mock P0).
  ListingTone get _tone => _ride ? OutingLook.plan : OutingLook.tone(_kind);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    for (final t in _tabs) {
      _c.ensure(t, _kind);
    }
    _c.refreshIfStale();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _scroll.position;
    if (p.maxScrollExtent > 0 && p.pixels >= p.maxScrollExtent - DS.s(300)) _c.loadMore(_shown, _kind);
  }

  Future<void> _refresh() => Future.wait([for (final t in _tabs) _c.load(t, _kind, force: true)]);

  List<OutingListState> get _all => [for (final t in _tabs) ..._c.sources(t, _kind)];

  List<Outing> _items(MyOutingsTab tab) {
    final seen = <String>{};
    return [for (final l in _c.sources(tab, _kind)) ...l.items.where((o) => seen.add(o.tripId))];
  }

  Future<void> _create() async {
    if (_opening) return;
    _opening = true;
    try {
      if (await PageSeams.ensureCanCreate(_kind)) await OutingNav.openCreate(_kind);
    } finally {
      _opening = false;
    }
  }

  Future<void> _open(Outing o, MyOutingsTab tab) async {
    await OutingNav.openPage(o.tripId);
    if (mounted && tab == MyOutingsTab.joined) await _c.load(tab, _kind);
  }

  void _select(MyOutingsTab tab) {
    if (tab == _picked) return;
    setState(() => _picked = tab);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DesignColors.brandTint,
        resizeToAvoidBottomInset: false,
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: OutingLook.pageGradient()),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
              child: RefreshIndicator(
                color: HubTokens.accent,
                onRefresh: _refresh,
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: PlainHeader(
                        title: _ride ? RideStrings.hubTitle : OutingStrings.tripsHeader,
                        subtitle: OutingStrings.tripsHeaderKicker,
                        trailing: const ExcludeSemantics(child: Art3D(asset: ListingArt.luggage, size: 52)),
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: DS.gapInsets(l: 18, t: 14, r: 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _startCard(),
                            Gap.v(14),
                            PageSeams.planStateStrip(),
                            OutingHubPage.lockedBanner(_kind),
                          ],
                        ),
                      ),
                    ),
                    _block(),
                    SliverToBoxAdapter(
                      child: Obx(() => Padding(
                            padding: EdgeInsets.only(top: DS.gv(12), bottom: DS.s(24) + MediaQuery.paddingOf(context).bottom),
                            child: SizedBox(
                              height: DS.s(24),
                              child: _all.any((l) => l.loadingMore.value)
                                  ? Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4)))
                                  : null,
                            ),
                          )),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _startCard() => Obx(() {
        final short = _tabs.any((t) => _items(t).isNotEmpty);
        if (_ride) {
          return _StartCard(
            key: OutingHubPage.startCardKey,
            tone: _tone,
            title: RideStrings.bannerTitle,
            line: RideStrings.bannerLine,
            art: HubArt.motorcycle,
            onTap: _create,
          );
        }
        return _event
            ? _StartCard(
                key: OutingHubPage.startCardKey,
                tone: OutingLook.event,
                title: OutingStrings.eventCardTitle,
                line: short ? OutingStrings.eventCardLineShort : OutingStrings.eventCardLine,
                art: ListingArt.ferrisWheel,
                onTap: _create,
              )
            : _StartCard(
                key: OutingHubPage.startCardKey,
                tone: OutingLook.plan,
                title: OutingStrings.planCardTitle,
                line: short ? OutingStrings.planCardLineShort : OutingStrings.planCardLine,
                art: HubArt.travelingCouple,
                onTap: _create,
              );
      });

  Widget _block() => Obx(() {
        final lists = {for (final t in _tabs) t: _items(t)};
        final filled = [for (final t in _tabs) if (lists[t]!.isNotEmpty) t];
        final all = _all;
        if (filled.isEmpty) {
          if (all.any((s) => s.loading.value || !s.loaded.value && !s.failed.value)) return SliverToBoxAdapter(child: _loading());
          if (all.any((s) => s.failed.value)) return SliverToBoxAdapter(child: _error());
        }
        // Until the user picks one, the first tab with something in it.
        final tab = _picked ?? (filled.isEmpty ? MyOutingsTab.mine : filled.first);
        _shown = tab;
        final items = lists[tab]!;
        return SliverMainAxisGroup(
          key: OutingHubPage.blockKey,
          slivers: [
            SliverToBoxAdapter(child: _title()),
            if (all.any((l) => l.offline.value))
              SliverToBoxAdapter(
                child: DisclaimerBanner(key: OutingHubPage.offlineKey, text: OutingStrings.offlineAction, margin: DS.gapInsets(l: 18, b: 12, r: 18)),
              ),
            SliverToBoxAdapter(
              child: ToneSegmentControl(
                key: OutingHubPage.tabsKey,
                labels: [for (final t in _tabs) _label(t)],
                selected: _tabs.indexOf(tab),
                tone: _tone,
                margin: DS.gapInsets(l: 18, r: 18),
                onTap: (i) => _select(_tabs[i]),
              ),
            ),
            if (items.isEmpty && _c.sources(tab, _kind).any((s) => s.loading.value || !s.loaded.value && !s.failed.value))
              SliverToBoxAdapter(child: _loading())
            else if (items.isEmpty && _c.sources(tab, _kind).any((s) => s.failed.value))
              SliverToBoxAdapter(child: _error())
            else if (tab == MyOutingsTab.mine)
              ..._grouped(items)
            else if (items.isEmpty)
              SliverToBoxAdapter(child: _emptyLine(tab == MyOutingsTab.joined ? OutingStrings.joinedEmpty(_kind) : OutingStrings.pastEmpty(_kind)))
            else
              _cards(items, tab),
          ],
        );
      });

  String _label(MyOutingsTab t) => switch (t) {
        MyOutingsTab.mine => _ride ? RideStrings.tabMine : OutingStrings.tabMyTrips,
        MyOutingsTab.joined => OutingStrings.tabJoined,
        MyOutingsTab.past => OutingStrings.tabPast,
      };

  Widget _title() => Padding(
        padding: DS.gapInsets(l: 20, t: 18, r: 20, b: 10),
        child: Semantics(
          header: true,
          child: Text(
            _ride ? RideStrings.yourRides : (_event ? TripStringsHub.yourEvents : OutingStrings.yourTrips),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0),
          ),
        ),
      );

  Widget _error() => Padding(
        key: OutingHubPage.errorKey,
        padding: DS.gapInsets(l: 18, t: 22, r: 18),
        child: StateCard.error(title: _all.where((s) => s.failed.value).firstOrNull?.error ?? OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: _refresh, padding: EdgeInsets.zero),
      );

  Widget _emptyLine(String text) => EmptySectionLine(text, padding: DS.gapInsets(l: 20, t: 8, r: 20, b: 4));

  Widget _loading() => Padding(
        key: OutingHubPage.loadingKey,
        padding: DS.gapInsets(l: 18, t: 22, r: 18),
        child: Column(children: [
          for (var i = 0; i < 2; i++) ...[if (i > 0) Gap.v(14), SkeletonBox(height: DS.s(190), borderRadius: DS.circular(OutingCardCover.radius))],
        ]),
      );

  List<Widget> _grouped(List<Outing> items) {
    final set = [for (final o in items) if (o.when is! OutingRough) o];
    final open = [for (final o in items) if (o.when is OutingRough) o];
    return [
      _groupLabel(OutingStrings.datesSet, OutingHubPage.datesSetKey),
      if (set.isEmpty) SliverToBoxAdapter(child: _emptyLine(OutingStrings.noDatedOnes)) else _cards(set, MyOutingsTab.mine),
      // An event or a ride always has a time, so it has no open-dates group.
      if (!_kind.isTimed || open.isNotEmpty) ...[
        _groupLabel(OutingStrings.datesOpen, OutingHubPage.datesOpenKey),
        if (open.isEmpty) SliverToBoxAdapter(child: _emptyLine(OutingStrings.noOpenOnes)) else _cards(open, MyOutingsTab.mine),
      ],
    ];
  }

  Widget _groupLabel(String text, Key key) => SliverToBoxAdapter(
        child: Padding(
          key: key,
          padding: DS.gapInsets(l: 20, t: 18, r: 20, b: 2),
          child: Semantics(header: true, child: Text(text, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
        ),
      );

  Widget _cards(List<Outing> items, MyOutingsTab tab) => SliverPadding(
        padding: DS.gapInsets(t: 4),
        sliver: SliverList.builder(
          itemCount: items.length,
          addAutomaticKeepAlives: false,
          itemBuilder: (context, i) {
            final o = items[i];
            return Padding(
              key: OutingHubPage.cardKey(o.tripId),
              padding: OutingListCard.ownsMargin(o) ? EdgeInsets.zero : DS.gapInsets(l: 18, t: 12, r: 18),
              child: OutingListCard(outing: o, onTap: () => _open(o, tab)),
            );
          },
        ),
      );
}

/// "Plan a trip" / "Create an event": the whole card is one tap.
class _StartCard extends StatelessWidget {
  const _StartCard({super.key, required this.tone, required this.title, required this.line, required this.art, required this.onTap});

  final ListingTone tone;
  final String title;
  final String line;
  final String art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$title. $line',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: Container(
            padding: DS.sym(h: 16, v: 18),
            decoration: BoxDecoration(
              gradient: tone.gradient,
              borderRadius: DS.circular(26),
              boxShadow: DS.shadows([BoxShadow(color: tone.g2.withValues(alpha: Alpha.v28), offset: const Offset(0, 8), blurRadius: 16)]),
            ),
            child: Row(
              children: [
                Art3D(asset: art, size: 96),
                Gap.h(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(title, maxLines: 1, softWrap: false, style: Ink3D.text(21, FontWeight.w700, Colors.white, letterSpacing: 0)),
                      ),
                      Gap.v(3),
                      Text(line, style: Ink3D.text(13, FontWeight.w400, Colors.white, height: 1.45, letterSpacing: 0)),
                      Gap.v(10),
                      Container(
                        padding: DS.sym(h: 22, v: 8),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(20)),
                        child: Text(OutingStrings.start, style: Ink3D.text(13, FontWeight.w700, tone.text, letterSpacing: 0)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
