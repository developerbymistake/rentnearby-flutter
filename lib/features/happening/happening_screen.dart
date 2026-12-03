import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../config/app_frame.dart';
import '../../config/app_tabs.dart';
import '../../controllers/location_controller.dart';
import '../../design/design.dart';
import '../../design/extra/ext_journeys.dart';
import '../../widgets/empty_section_line.dart';
import '../../widgets/location_gate_actions.dart';
import '../../widgets/tab_header.dart';
import '../explore/explore_nav.dart';
import '../outings/feed/travel_mode_city_sheet.dart';
import '../outings/outing_strings.dart';
import '../outings/outing_look.dart';
import '../outings/page/sections/outing_section_card.dart';
import '../people/near/locked_people_block.dart';
import '../people/near/people_near_rail.dart';
import '../plan_limits/item_limit_models.dart';
import '../plan_limits/plus_gate.dart';
import 'happening_controller.dart';
import 'happening_strings.dart';
import 'widgets/event_poster_tile.dart';
import 'widgets/happening_skeleton.dart';
import 'widgets/location_off_cards.dart';
import 'widgets/teleport_banner.dart';

/// Second tab of a traveller (mock section B): Teleport banner, People Near You, Events Near You, in-tab location states.
class HappeningScreen extends StatefulWidget {
  const HappeningScreen({super.key, this.controller});

  /// Tests pass their own controller; the app puts one on the first visit.
  final HappeningController? controller;

  static const Key backKey = ValueKey('happening_back_to_my_city');
  static const Key placeKey = ValueKey('happening_place');
  static const Key areaKey = ValueKey('happening_area');
  static const Key noAreaKey = ValueKey('happening_no_area');
  static const Key errorKey = ValueKey('happening_error');
  static const Key offlineBannerKey = ValueKey('happening_offline_banner');
  static const Key eventsTitleKey = ValueKey('happening_events_title');
  static const Key gridKey = ValueKey('happening_events_grid');

  @override
  State<HappeningScreen> createState() => _HappeningScreenState();
}

class _HappeningScreenState extends State<HappeningScreen> {
  late final HappeningController _c;

  LocationController? get _loc => Get.isRegistered<LocationController>() ? Get.find<LocationController>() : null;

  @override
  void initState() {
    super.initState();
    final given = widget.controller;
    if (given != null) {
      _c = HappeningController.maybe == given ? given : Get.put(given);
    } else {
      _c = HappeningController.maybe ?? Get.put(HappeningController());
    }
    _c.onPlusRequired = _plusRefused;
    _c.scroll.addListener(_onScroll);
    unawaited(_c.open());
  }

  @override
  void dispose() {
    if (!_c.isClosed) _c.scroll.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    final p = _c.scroll.position;
    if (p.maxScrollExtent > 0 && p.pixels >= p.maxScrollExtent - DS.s(600)) _c.loadMoreEvents();
  }

  void _plusRefused(PlusRequiredData d) {
    if (!mounted) return;
    PlusGate.show(context, d.feature, data: {'feature': d.feature, 'canUpgrade': d.canUpgrade, 'planState': d.planStateWire});
  }

  Future<void> _teleport() async {
    if (!_c.travelModeOn) {
      await PlusGate.show(context, PlusFeatures.travelMode,
          art: ListingArt.airplane, title: OutingStrings.travelMode, line: HappeningStrings.travelModePlus, single: true);
      return;
    }
    final picked = await TravelModeCitySheet.show(context,
        homeCity: _c.ownCity?.name,
        title: HappeningStrings.travelModeTitle,
        line: HappeningStrings.travelModePick,
        info: HappeningStrings.travelModeInfo);
    if (picked != null && mounted) await _c.teleport(picked);
  }

  @override
  Widget build(BuildContext context) {
    final page = ListingPalette.indigo.page;
    return Scaffold(
      backgroundColor: page,
      resizeToAvoidBottomInset: false,
      body: TabEntrance(
        tab: AppTabs.happening,
        child: BlueTabFrame(
          bellOnly: true,
          title: HappeningStrings.title,
          subtitleChild: Obx(() => _PlaceLine(name: _c.placeName)),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
              child: RefreshIndicator(
                color: ListingPalette.indigo.g2,
                onRefresh: _c.pullRefresh,
                child: CustomScrollView(
                  controller: _c.scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    Obx(_top),
                    Obx(_body),
                    SliverToBoxAdapter(child: SizedBox(height: BarMetrics.bodyBottomOf(context))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _top() {
    final banner = _c.showOfflineBanner && _c.view == HappeningView.content;
    final tele = _c.showTeleport;
    return SliverMainAxisGroup(slivers: [
      if (banner)
        const SliverToBoxAdapter(child: JourneyBanner3D(key: HappeningScreen.offlineBannerKey, text: HappeningStrings.offlineSaved)),
      if (tele)
        SliverToBoxAdapter(
          child: Padding(padding: DS.insets(l: 18, r: 18).copyWith(top: DS.gv(banner ? 14 : 18)), child: TeleportBanner(onTap: _teleport)),
        ),
      if (_c.teleported)
        SliverToBoxAdapter(
          child: Padding(
            padding: DS.insets(l: 18, r: 18).copyWith(top: DS.gv(tele ? 10 : (banner ? 14 : 18))),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutingPill(key: HappeningScreen.backKey, label: HappeningStrings.backToMyCity, tone: OutingLook.plan, onTap: _c.backToMyCity),
            ),
          ),
        ),
    ]);
  }

  Widget _body() {
    switch (_c.view) {
      case HappeningView.locationOff:
        final loc = _loc;
        return SliverToBoxAdapter(
          child: loc == null ? const SizedBox.shrink() : LocationOffCards(action: LocationGateActions.enable(loc)),
        );
      case HappeningView.unsupported:
        final loc = _loc;
        final again = loc == null ? null : LocationGateActions.recheckArea(loc);
        return SliverToBoxAdapter(
          child: Padding(
            key: HappeningScreen.areaKey,
            padding: DS.gapInsets(t: 14),
            child: StateCard(
              title: LocationGateActions.areaTitle,
              message: LocationGateActions.areaLine,
              asset: ListingArt.worldMap,
              actionLabel: again?.label,
              onAction: again == null
                  ? null
                  : () {
                      again.onTap();
                      if (_c.outside.value) unawaited(_c.pullRefresh());
                    },
            ),
          ),
        );
      case HappeningView.loading:
        return const SliverToBoxAdapter(child: HappeningSkeleton());
      case HappeningView.noArea:
        return SliverToBoxAdapter(
          child: Padding(
            key: HappeningScreen.noAreaKey,
            padding: DS.gapInsets(l: 30, t: 50, r: 30),
            child: Column(children: [
              ExcludeSemantics(child: Art3D(asset: ListingArt.roundPushpin, size: 96, shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.22)),
              Gap.v(10),
              Text(HappeningStrings.noAreaYet, textAlign: TextAlign.center, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            ]),
          ),
        );
      case HappeningView.failed || HappeningView.offline:
        return SliverToBoxAdapter(
          child: Padding(
            key: HappeningScreen.errorKey,
            padding: DS.gapInsets(t: 40),
            child: StateCard.error(
              title: _c.view == HappeningView.offline ? OutingStrings.offlineAction : OutingStrings.failed,
              actionLabel: OutingStrings.retry,
              onAction: _c.pullRefresh,
            ),
          ),
        );
      case HappeningView.content:
        return SliverMainAxisGroup(slivers: [_people(), ..._events()]);
    }
  }

  Widget _people() {
    final p = _c.people.value;
    if (!p.isOpen && p.lockedCount > 0) return SliverToBoxAdapter(child: LockedPeopleBlock(count: p.lockedCount));
    final city = _c.teleportCity.value?.key;
    return SliverToBoxAdapter(
      child: PeopleNearRail(people: p.isOpen ? p.items : const [], onMore: () => ExploreNav.openPeopleNear(cityKey: city)),
    );
  }

  List<Widget> _events() {
    final items = _c.events.toList();
    const title = SliverToBoxAdapter(child: TitleRow3D(key: HappeningScreen.eventsTitleKey, title: HappeningStrings.events));
    if (items.isEmpty) return const [title, SliverToBoxAdapter(child: EmptySectionLine(HappeningStrings.noEvents))];
    return [
      title,
      SliverLayoutBuilder(builder: (context, box) {
        final width = (box.crossAxisExtent - DS.s(24) - DS.gh(12)) / 2;
        return SliverPadding(
          padding: DS.insets(l: 12, t: 2, r: 12),
          sliver: SliverGrid.builder(
            key: HappeningScreen.gridKey,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: DS.gh(12),
              mainAxisSpacing: DS.gh(12),
              mainAxisExtent: EventPosterTile.heightOf(context, width),
            ),
            itemCount: items.length,
            addAutomaticKeepAlives: false,
            itemBuilder: (context, i) => EventPosterTile(outing: items[i]),
          ),
        );
      }),
    ];
  }
}

/// Header line under the title (mock `.r2`): green pin dot + "in `District`"; no place text when unknown.
class _PlaceLine extends StatelessWidget {
  const _PlaceLine({required this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    final n = name;
    return Row(
      key: HappeningScreen.placeKey,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: DS.s(26),
          height: DS.s(26),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: HappeningLook.pinFill, shape: BoxShape.circle),
          child: ExcludeSemantics(child: Icon(Icons.location_on_rounded, size: DS.s(14), color: HappeningLook.green)),
        ),
        if (n != null) ...[
          SizedBox(width: DS.gh(9)),
          Flexible(child: Text(HappeningStrings.inPlace(n), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ],
    );
  }
}
