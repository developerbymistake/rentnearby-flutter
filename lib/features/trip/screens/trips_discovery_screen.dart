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
import '../../face/face_gate.dart';
import '../../face/face_gate_strings.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_route_names.dart';
import '../data/trip_city_catalog.dart';
import '../widgets/hub/hub_page_background.dart';
import '../widgets/hub/hub_tile.dart';
import '../widgets/hub/hub_tile_config.dart';
import '../widgets/hub/hub_tokens.dart';
import '../trip_strings_hub.dart';

/// Trips tab: the header and the hub tiles only. CREATE TRIP, CREATE EVENT and CREATE BIKE RIDE open their pages.
class TripsDiscoveryScreen extends StatefulWidget {
  const TripsDiscoveryScreen({super.key});

  static Key tileKey(String id) => ValueKey('hub-tile-$id');

  @override
  State<TripsDiscoveryScreen> createState() => _TripsDiscoveryScreenState();
}

class _TripsDiscoveryScreenState extends State<TripsDiscoveryScreen> {
  Worker? _tabWorker;
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _warmCatalog();
    if (Get.isRegistered<AuthController>()) {
      _tabWorker = ever<int>(Get.find<AuthController>().tabIndex, (i) {
        if (i != AppTabs.trips || !mounted) return;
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

  static FaceGateReason? _gateReason(String? route) => switch (route) {
    OutingRouteNames.plansHub => FaceGateReason.createPlan,
    OutingRouteNames.eventsHub => FaceGateReason.createEvent,
    OutingRouteNames.ridesHub => FaceGateReason.createRide,
    OutingRouteNames.feed => FaceGateReason.join,
    _ => null,
  };

  Future<void> _open(HubTileConfig c) async {
    final reason = _gateReason(c.route);
    if (reason != null && !await FaceGate.ensure(reason, context)) return;
    if (!mounted) return;
    switch (c.route) {
      case OutingRouteNames.plansHub:
        OutingNav.openHub(OutingKind.plan);
      case OutingRouteNames.eventsHub:
        OutingNav.openHub(OutingKind.event);
      case OutingRouteNames.ridesHub:
        OutingNav.openHub(OutingKind.ride);
      case OutingRouteNames.feed:
        OutingNav.openFeed();
      case AppRoutes.stayBrowse:
        SeekerPlaces.openStays();
      case AppRoutes.taxiBrowse:
        SeekerPlaces.openTaxi();
    }
  }

  static GlobalKey? _tourKey(String id) => switch (id) {
        HubTiles.plansId => TourKeys.tripsPlanCard,
        HubTiles.eventsId => TourKeys.tripsEventCard,
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final page = Scaffold(
      backgroundColor: HubTokens.statusStrip,
      resizeToAvoidBottomInset: false,
      body: TabHeaderFrame(
        title: TripStringsHub.needTitle,
        subtitle: TripStringsHub.needSub,
        hideEnquiries: true,
        color: HubTokens.statusStrip,
        child: RefreshIndicator(
          color: HubTokens.accent,
          onRefresh: () => _warmCatalog(force: true),
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              child: HubPageBackground(
                minHeight: box.maxHeight,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [_tiles(), SizedBox(height: BarMetrics.bodyBottomOf(context))],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return TabEntrance(tab: AppTabs.trips, child: page);
  }

  Widget _tiles() {
    Widget column() {
      final tiles = HubTiles.visible();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, t) in tiles.indexed)
            Padding(
              padding: EdgeInsets.fromLTRB(DS.s(16), DS.gv(i == 0 ? 20 : 34), DS.s(16), 0),
              child: _tile(t),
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

  Widget _tile(HubTileConfig t) {
    final tile = HubTile(key: TripsDiscoveryScreen.tileKey(t.id), config: t, onTap: () => _open(t));
    final tour = _tourKey(t.id);
    return tour == null ? tile : KeyedSubtree(key: tour, child: tile);
  }
}
