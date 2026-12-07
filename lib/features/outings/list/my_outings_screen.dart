import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../design/extra/tone_segment_control.dart';
import '../../../widgets/empty_section_line.dart';
import '../../trip/widgets/hub/hub_art.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import '../controllers/my_outings_controller.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_route_names.dart';
import '../outing_strings.dart';
import 'my_outing_card.dart';
import 'my_outings_header.dart';
import 'outing_cards.dart';

/// `/my-outings`: "My Trips" (plans) or "My Events" (events) by the route's kind, plans without one. Tabs own / Joined /
/// Past; the own tab groups "Dates set" and "Dates open"; Joined lists the open requests first; Past is muted.
class MyOutingsScreen extends StatefulWidget {
  const MyOutingsScreen({super.key, this.initialTab, this.initialKind, this.controller});

  final MyOutingsTab? initialTab;
  final OutingKind? initialKind;
  final MyOutingsController? controller;

  static const Key tabsKey = ValueKey('my_outings_tabs');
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
  late final OutingKind _kind;

  static const _tabs = [MyOutingsTab.mine, MyOutingsTab.joined, MyOutingsTab.past];

  @override
  void initState() {
    super.initState();
    final a = OutingNav.args();
    _tab = widget.initialTab ?? MyOutingsTab.parse(a['tab']);
    _kind = widget.initialKind ?? OutingKind.parse(a[OutingRouteArgs.kind] ?? a[OutingRouteArgs.chip]);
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

  String get _emptyArtAsset => switch (_kind) {
        OutingKind.event => ListingArt.ferrisWheel,
        OutingKind.ride => HubArt.motorcycle,
        OutingKind.plan => HubArt.travelingCouple,
      };

  String get _title => switch (_kind) {
        OutingKind.event => OutingStrings.myEvents,
        OutingKind.ride => OutingStrings.myRides,
        OutingKind.plan => OutingStrings.tabMyTrips,
      };

  void _select(MyOutingsTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _c.ensure(tab, _kind);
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
                    child: MyOutingsHeader(title: _title, onBack: () => Navigator.of(context).maybePop()),
                  ),
                  SliverToBoxAdapter(
                    child: ToneSegmentControl(
                      key: MyOutingsScreen.tabsKey,
                      labels: [_title, OutingStrings.tabJoined, OutingStrings.tabPast],
                      selected: _tabs.indexOf(_tab),
                      tone: OutingLook.plan,
                      margin: DS.gapInsets(l: 20, t: 12, r: 20),
                      onTap: (i) => _select(_tabs[i]),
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
          if (items.isEmpty) {
            final busy = _state(all);
            if (busy != null) return SliverToBoxAdapter(child: busy);
          }
          if (_tab != MyOutingsTab.mine) {
            if (items.isNotEmpty) return _cards(items);
            return SliverToBoxAdapter(
              key: MyOutingsScreen.emptyKey,
              child: _emptyArt(_tab == MyOutingsTab.joined ? OutingStrings.joinedEmpty(_kind) : OutingStrings.pastEmpty(_kind)),
            );
          }
          final set = [for (final o in items) if (o.when is! OutingRough) o];
          final open = [for (final o in items) if (o.when is OutingRough) o];
          return SliverMainAxisGroup(key: items.isEmpty ? MyOutingsScreen.emptyKey : null, slivers: [
            _label(OutingStrings.datesSet, MyOutingsScreen.datesSetKey),
            if (set.isEmpty) SliverToBoxAdapter(child: _emptyLine(OutingStrings.noDatedOnes)) else _cards(set),
            // An event or a ride always has a time, so it has no open-dates group.
            if (!_kind.isTimed || open.isNotEmpty) ...[
              _label(OutingStrings.datesOpen, MyOutingsScreen.datesOpenKey),
              if (open.isEmpty) SliverToBoxAdapter(child: _emptyLine(OutingStrings.noOpenOnes)) else _cards(open),
            ],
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
              padding: own ? EdgeInsets.zero : DS.gapInsets(l: 20, t: 12, r: 20),
              child: OutingListCard(outing: o, photo: true, onTap: () => _open(o)),
            );
          },
        ),
      );

  Widget _emptyLine(String text) => EmptySectionLine(text, padding: DS.gapInsets(l: 22, t: 12, r: 22, b: 4));

  Widget _emptyArt(String text) => Padding(
        padding: DS.gapInsets(l: 30, t: 72, r: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Art3D(asset: _emptyArtAsset, size: 150)),
            Gap.v(14),
            Text(text, textAlign: TextAlign.center, style: EmptySectionLine.style),
          ],
        ),
      );

  /// Loading or failed; null once the lists are loaded and simply empty.
  Widget? _state(List<OutingListState> all) {
    if (all.any((s) => s.loading.value || !s.loaded.value && !s.failed.value)) {
      return Padding(
        key: MyOutingsScreen.loadingKey,
        padding: DS.gapInsets(l: 20, t: 18, r: 20),
        child: Column(children: [
          for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.v(12), SkeletonBox(height: DS.s(MyOutingCard.skeletonHeight), borderRadius: DS.circular(MyOutingCard.radius))],
        ]),
      );
    }
    if (all.any((s) => s.failed.value)) {
      return Padding(
        key: MyOutingsScreen.errorKey,
        padding: DS.gapInsets(t: 40),
        child: StateCard.error(title: all.where((s) => s.failed.value).firstOrNull?.error ?? OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: () => _c.load(_tab, _kind, force: true)),
      );
    }
    return null;
  }
}
