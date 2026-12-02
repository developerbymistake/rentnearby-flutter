import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../config/app_frame.dart';
import '../../../config/app_routes.dart';
import '../../../config/app_tabs.dart';
import '../../../controllers/auth_controller.dart';
import '../../../controllers/tab_config_controller.dart';
import '../../../navigation/seeker_places.dart';
import '../../../navigation/tour_keys.dart';
import '../../../widgets/tab_header.dart';
import '../../outings/controllers/my_outings_controller.dart';
import '../../outings/list/outing_cards.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_route_names.dart';
import '../../outings/outing_strings.dart';
import '../../outings/page/page_seams.dart';
import '../data/trip_city_catalog.dart';
import '../widgets/hub/hub_art.dart';
import '../widgets/hub/hub_page_background.dart';
import '../widgets/hub/hub_section_title.dart';
import '../widgets/hub/hub_tile.dart';
import '../widgets/hub/hub_tile_config.dart';
import '../widgets/hub/hub_tokens.dart';
import '../trip_strings_hub.dart';

/// Trips tab (frames 0, 0b): BOTH start cards always, the plan state strip and locked banner under them, "Your trips"
/// (first three cards + See all, no paging), then the kept hub tiles.
class TripsDiscoveryScreen extends StatefulWidget {
  const TripsDiscoveryScreen({super.key, this.controller});

  final MyOutingsController? controller;

  static const Key planCardKey = ValueKey('trips_plan_card');
  static const Key eventCardKey = ValueKey('trips_event_card');
  static const Key seeAllKey = ValueKey('trips_see_all');
  static const Key emptyKey = ValueKey('trips_your_empty');
  static const Key loadingKey = ValueKey('trips_your_loading');
  static const Key errorKey = ValueKey('trips_your_error');

  @override
  State<TripsDiscoveryScreen> createState() => _TripsDiscoveryScreenState();
}

class _TripsDiscoveryScreenState extends State<TripsDiscoveryScreen> {
  late final MyOutingsController _trips = widget.controller ?? MyOutingsController.to;
  Worker? _tabWorker;
  final _scroll = ScrollController();
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _warmCatalog();
    _trips.ensure(MyOutingsTab.mine, null);
    if (Get.isRegistered<AuthController>()) {
      _tabWorker = ever<int>(Get.find<AuthController>().tabIndex, (i) {
        if (i != AppTabs.trips || !mounted) return;
        _trips.refreshIfStale();
        _warmCatalog();
      });
    }
  }

  @override
  void dispose() {
    _tabWorker?.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _warmCatalog({bool force = false}) async {
    final catalog = TripCityCatalog.to;
    catalog.warmFromDisk();
    try {
      await catalog.load(force: force);
    } catch (_) {}
  }

  Future<void> _create(OutingKind kind) async {
    if (_opening) return;
    _opening = true;
    try {
      if (await PageSeams.ensureCanCreate(kind)) await OutingNav.openCreate(kind);
    } finally {
      _opening = false;
    }
  }

  void _open(HubTileConfig c) {
    switch (c.route) {
      case OutingRouteNames.feed:
        OutingNav.openFeed();
      case AppRoutes.stayBrowse:
        SeekerPlaces.openStays();
      case AppRoutes.taxiBrowse:
        SeekerPlaces.openTaxi();
    }
  }

  Widget _center(Widget child) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth), child: child),
      );

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      backgroundColor: HubTokens.statusStrip,
      resizeToAvoidBottomInset: false,
      body: TabHeaderFrame(
        title: OutingStrings.tripsHeader,
        subtitle: OutingStrings.tripsHeaderKicker,
        color: HubTokens.statusStrip,
        child: RefreshIndicator(
          color: HubTokens.accent,
          onRefresh: () async {
            await Future.wait([_trips.load(MyOutingsTab.mine, null, force: true), _warmCatalog(force: true)]);
          },
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              child: HubPageBackground(minHeight: box.maxHeight, child: _content(context)),
            ),
          ),
        ),
      ),
    );
    return TabEntrance(tab: AppTabs.trips, child: page);
  }

  Widget _content(BuildContext context) => _center(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: DS.gapInsets(l: 20, t: 14, r: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _startCards(),
                  Gap.v(14),
                  PageSeams.planStateStrip(),
                  PageSeams.lockedItemsBanner(),
                  _yourTrips(),
                ],
              ),
            ),
            _tiles(),
            SizedBox(height: BarMetrics.bodyBottomOf(context)),
          ],
        ),
      );

  // Frame 0b (the user has trips) uses the short lines so "Your trips" fits on the first screen.
  Widget _startCards() => Obx(() {
        final short = _trips.home.items.isNotEmpty;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            CreateHeroCard(
              key: TripsDiscoveryScreen.planCardKey,
              tone: OutingLook.plan,
              title: OutingStrings.planCardTitle,
              line: short ? OutingStrings.planCardLineShort : OutingStrings.planCardLine,
              art: HubArt.travelingCouple,
              actionLabel: OutingStrings.start,
              tourKey: TourKeys.tripsPlanCard,
              onTap: () => _create(OutingKind.plan),
            ),
            Gap.v(18),
            CreateHeroCard(
              key: TripsDiscoveryScreen.eventCardKey,
              tone: OutingLook.event,
              title: OutingStrings.eventCardTitle,
              line: short ? OutingStrings.eventCardLineShort : OutingStrings.eventCardLine,
              art: ListingArt.ferrisWheel,
              actionLabel: OutingStrings.start,
              notch: OutingLook.cardNotch,
              tourKey: TourKeys.tripsEventCard,
              onTap: () => _create(OutingKind.event),
            ),
          ],
        );
      });

  Widget _yourTrips() => Obx(() {
        final s = _trips.home;
        final top = s.items.take(MyOutingsController.homeCount).toList();
        final children = <Widget>[];
        if (top.isEmpty) {
          if (s.loading.value || (!s.loaded.value && !s.failed.value)) {
            children.add(Column(key: TripsDiscoveryScreen.loadingKey, children: [
              SkeletonBox(height: DS.s(64), borderRadius: OutingLook.cardRadius(notch: OutingLook.plainCardNotch)),
              Gap.v(8),
              SkeletonBox(height: DS.s(64), borderRadius: OutingLook.cardRadius(notch: OutingLook.plainCardNotch)),
            ]));
          } else if (s.failed.value) {
            children.add(StateCard.error(
              key: TripsDiscoveryScreen.errorKey,
              title: OutingStrings.failed,
              actionLabel: OutingStrings.retry,
              onAction: () => _trips.load(MyOutingsTab.mine, null, force: true),
              padding: EdgeInsets.zero,
            ));
          } else {
            children.add(const InfoNote(key: TripsDiscoveryScreen.emptyKey, text: OutingStrings.noTripsYet));
          }
        } else {
          for (final o in top) {
            children.add(Padding(
              key: ValueKey('trips_home_${o.tripId}'),
              padding: DS.gapInsets(b: 8),
              child: OutingListCard(outing: o, compact: true, onTap: () => OutingNav.openPage(o.tripId)),
            ));
          }
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: DS.gapInsets(l: 2, t: 22, r: 2, b: 12),
              child: Row(
                children: [
                  Expanded(child: Semantics(header: true, child: Text(OutingStrings.yourTrips, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)))),
                  if (top.isNotEmpty)
                    Tap3D(
                      key: TripsDiscoveryScreen.seeAllKey,
                      onTap: () => OutingNav.openMyOutings(),
                      label: OutingStrings.seeAll,
                      child: Padding(
                        padding: DS.sym(v: 6),
                        child: Text('${OutingStrings.seeAll} ›', style: Ink3D.text(14, FontWeight.w400, OutingLook.plan.text, letterSpacing: 0)),
                      ),
                    ),
                ],
              ),
            ),
            ...children,
          ],
        );
      });

  Widget _tiles() {
    Widget column() {
      final tiles = HubTiles.visible();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const HubSectionTitle(title: TripStringsHub.needTitle, sub: TripStringsHub.needSub, top: 26),
          for (final (i, t) in tiles.indexed)
            Padding(
              padding: EdgeInsets.fromLTRB(DS.s(16), DS.gv(i == 0 ? 20 : 34), DS.s(16), 0),
              child: HubTile(key: ValueKey('hub-tile-${t.id}'), config: t, onTap: () => _open(t)),
            ),
        ],
      );
    }

    if (!Get.isRegistered<TabConfigController>()) return column();
    return Obx(() {
      TabConfigController.to.version.value;
      return column();
    });
  }
}
