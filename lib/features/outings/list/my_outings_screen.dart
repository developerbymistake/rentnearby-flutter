import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../buddy/shared/widgets/segment_tabs.dart';
import '../../trip/widgets/hub/hub_header.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import '../controllers/my_outings_controller.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_strings.dart';
import '../page/outing_page_strings.dart';
import 'outing_cards.dart';
import 'outing_filter_chips.dart';

/// `/my-outings` (frames 15, E14, 15b, X4): ONE layout. Tabs My Trips / Joined / Past, chips All / Plans / Events;
/// on My Trips the cards sit in "Dates set" and "Dates open"; Joined lists the open requests first; Past is muted and
/// has no groups.
class MyOutingsScreen extends StatefulWidget {
  const MyOutingsScreen({super.key, this.initialTab, this.initialKind, this.controller});

  final MyOutingsTab? initialTab;
  final OutingKind? initialKind;
  final MyOutingsController? controller;

  static const Key tabsKey = ValueKey('my_outings_tabs');
  static const Key chipsKey = ValueKey('my_outings_chips');
  static const Key datesSetKey = ValueKey('my_outings_dates_set');
  static const Key datesOpenKey = ValueKey('my_outings_dates_open');
  static const Key emptyKey = ValueKey('my_outings_empty');
  static const Key errorKey = ValueKey('my_outings_error');
  static const Key loadingKey = ValueKey('my_outings_loading');
  static const Key offlineKey = ValueKey('my_outings_offline');

  static Key cardKey(String tripId) => ValueKey('my_outing_$tripId');

  @override
  State<MyOutingsScreen> createState() => _MyOutingsScreenState();
}

class _MyOutingsScreenState extends State<MyOutingsScreen> {
  late final MyOutingsController _c = widget.controller ?? MyOutingsController.to;
  final _scroll = ScrollController();
  late MyOutingsTab _tab;
  OutingKind? _kind;

  static const _tabs = [MyOutingsTab.mine, MyOutingsTab.joined, MyOutingsTab.past];
  static const _chips = <OutingKind?>[null, OutingKind.plan, OutingKind.event];

  @override
  void initState() {
    super.initState();
    final a = OutingNav.args();
    _tab = widget.initialTab ?? MyOutingsTab.parse(a['tab']);
    final chip = a['chip'];
    _kind = widget.initialKind ?? (chip == null ? null : OutingKind.parse(chip));
    _scroll.addListener(_onScroll);
    _c.ensure(_tab, _kind);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _scroll.position;
    if (p.maxScrollExtent > 0 && p.pixels >= p.maxScrollExtent - DS.s(300)) _c.loadMore(_tab, _kind);
  }

  void _select(MyOutingsTab tab, OutingKind? kind) {
    if (tab == _tab && kind == _kind) return;
    setState(() {
      _tab = tab;
      _kind = kind;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _c.ensure(tab, kind);
  }

  Future<void> _open(Outing o) async {
    await OutingNav.openPage(o.tripId);
    if (mounted && _tab == MyOutingsTab.joined) await _c.load(_tab, _kind);
  }

  @override
  Widget build(BuildContext context) {
    final all = _c.sources(_tab, _kind);
    return Scaffold(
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
              onRefresh: () => _c.load(_tab, _kind, force: true),
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: SafeArea(
                      bottom: false,
                      child: HubHeader(title: OutingPageStrings.myTrips, lead: OutingStrings.tripsHeaderKicker, back: true, minHeight: 96, titleTop: 20, onBack: () => Navigator.of(context).maybePop()),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SegmentTabs(
                      key: MyOutingsScreen.tabsKey,
                      labels: const [OutingStrings.tabMyTrips, OutingStrings.tabJoined, OutingStrings.tabPast],
                      selected: _tabs.indexOf(_tab),
                      tone: OutingLook.plan,
                      margin: DS.gapInsets(l: 20, t: 4, r: 20),
                      onTap: (i) => _select(_tabs[i], _kind),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: DS.gapInsets(l: 20, t: 12, r: 20, b: 2),
                      child: OutingFilterChips(
                        key: MyOutingsScreen.chipsKey,
                        tone: OutingLook.plan,
                        picks: const [
                          QuickPick(id: 'all', label: OutingStrings.chipAll),
                          QuickPick(id: 'plan', label: OutingStrings.chipPlans),
                          QuickPick(id: 'event', label: OutingStrings.chipEvents),
                        ],
                        selectedId: _kind?.wire ?? 'all',
                        onPick: (p) => _select(_tab, _chips[['all', 'plan', 'event'].indexOf(p.id)]),
                      ),
                    ),
                  ),
                  ..._body(all),
                  SliverToBoxAdapter(
                    child: Obx(() => Padding(
                          padding: EdgeInsets.only(top: DS.gv(12), bottom: DS.s(24) + MediaQuery.paddingOf(context).bottom),
                          child: SizedBox(
                            height: DS.s(24),
                            child: all.any((l) => l.loadingMore.value) ? Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4))) : null,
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
  }

  List<Widget> _body(List<OutingListState> all) => [
        SliverToBoxAdapter(
          child: Obx(() => all.any((l) => l.offline.value)
              ? DisclaimerBanner(key: MyOutingsScreen.offlineKey, text: OutingStrings.offlineAction, margin: DS.gapInsets(l: 20, t: 12, r: 20))
              : const SizedBox.shrink()),
        ),
        Obx(() {
          final seen = <String>{};
          final items = [for (final l in all) ...l.items.where((o) => seen.add(o.tripId))];
          if (items.isEmpty) return SliverToBoxAdapter(child: _state(all));
          if (_tab != MyOutingsTab.mine) return _cards(items);
          final set = [for (final o in items) if (o.when is! OutingRough) o];
          final open = [for (final o in items) if (o.when is OutingRough) o];
          return SliverMainAxisGroup(slivers: [
            if (set.isNotEmpty) ...[_label(OutingStrings.datesSet, MyOutingsScreen.datesSetKey), _cards(set)],
            if (open.isNotEmpty) ...[_label(OutingStrings.datesOpen, MyOutingsScreen.datesOpenKey), _cards(open)],
          ]);
        }),
      ];

  Widget _label(String text, Key key) => SliverToBoxAdapter(
        child: Padding(
          key: key,
          padding: DS.gapInsets(l: 22, t: 22, r: 22, b: 2),
          child: Semantics(header: true, child: Text(text, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
        ),
      );

  Widget _cards(List<Outing> items) => SliverPadding(
        padding: DS.gapInsets(t: 4),
        sliver: SliverList.builder(
          itemCount: items.length,
          addAutomaticKeepAlives: false,
          itemBuilder: (context, i) {
            final o = items[i];
            final own = OutingListCard.ownsMargin(o);
            return Padding(
              key: MyOutingsScreen.cardKey(o.tripId),
              padding: own ? EdgeInsets.zero : DS.gapInsets(l: 20, t: 14, r: 20),
              child: OutingListCard(outing: o, onTap: () => _open(o)),
            );
          },
        ),
      );

  Widget _state(List<OutingListState> all) {
    if (all.any((s) => s.loading.value || !s.loaded.value && !s.failed.value)) {
      return Padding(
        key: MyOutingsScreen.loadingKey,
        padding: DS.gapInsets(l: 20, t: 18, r: 20),
        child: Column(children: [
          for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.v(16), SkeletonBox(height: DS.s(112), borderRadius: OutingLook.cardRadius())],
        ]),
      );
    }
    if (all.any((s) => s.failed.value)) {
      return Padding(
        key: MyOutingsScreen.errorKey,
        padding: DS.gapInsets(t: 40),
        child: StateCard.error(title: OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: () => _c.load(_tab, _kind, force: true)),
      );
    }
    final (title, line) = _emptyCopy();
    return Padding(
      key: MyOutingsScreen.emptyKey,
      padding: DS.gapInsets(l: 30, t: 70, r: 30),
      child: Column(
        children: [
          ExcludeSemantics(child: Art3D(asset: ListingArt.compass, size: 118, shadowOffset: const Offset(5, 8), shadowBlur: 6, shadowAlpha: 0.22)),
          Gap.v(10),
          Text(title, textAlign: TextAlign.center, style: Ink3D.text(20, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          Gap.v(6),
          Text(line, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
        ],
      ),
    );
  }

  (String, String) _emptyCopy() {
    if (_tab == MyOutingsTab.past) return (OutingStrings.emptyPastTitle, OutingStrings.emptyPastLine);
    if (_kind == OutingKind.event) return (OutingStrings.emptyEventsTitle, OutingStrings.emptyEventsLine);
    if (_kind == OutingKind.plan) return (OutingStrings.emptyPlansTitle, OutingStrings.emptyPlansLine);
    if (_tab == MyOutingsTab.joined) return (OutingStrings.emptyJoinedTitle, OutingStrings.emptyJoinedLine);
    return (OutingStrings.emptyMineTitle, OutingStrings.emptyMineLine);
  }
}
