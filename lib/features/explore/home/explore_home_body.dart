import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../config/app_constants.dart';
import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../design/extra/instagram_look.dart';
import '../../outings/outing_strings.dart';
import '../../seeker_home/seeker_home_parts.dart';
import '../../trip/widgets/trip_popular_rail.dart';
import '../explore_nav.dart';
import '../explore_route_names.dart';
import '../models/explore_models.dart';
import '../next_up/next_up_controller.dart';
import '../next_up/next_up_rail.dart';
import '../widgets/rail_chevron.dart';
import 'destinations_store.dart';
import 'explore_home_controller.dart';
import '../../trip/enquiries/my_enquiry_count_controller.dart';
import 'explore_strings.dart';
import 'latest_events_rail.dart';
import 'plans_rail.dart';
import '../../rides/surf/ride_squads_rail.dart';
import 'recommended_rail.dart';

/// E-B1 body under the pinned search pill: the Requests / Enquiries / Jobs card, the next trip's card when one needs something, then Recommended, Popular
/// Destinations, Trending, Latest Events, Ride Squads Near You, Upcoming, Follow us.
/// A section without data keeps its heading; Follow us is always there.
class ExploreHomeBody extends StatefulWidget {
  const ExploreHomeBody({super.key, required this.controller});

  final ExploreHomeController controller;

  static const Key scrollKey = ValueKey('explore_scroll');
  static const Key skeletonKey = ValueKey('explore_skeleton');
  static const Key offlineKey = ValueKey('explore_offline');
  static const Key errorKey = ValueKey('explore_error');
  static const Key destinationsKey = ValueKey('explore_destinations');

  @override
  State<ExploreHomeBody> createState() => _ExploreHomeBodyState();
}

class _ExploreHomeBodyState extends State<ExploreHomeBody> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<int> _replay = ValueNotifier<int>(0);
  int _revision = 0;

  ExploreHomeController get _c => widget.controller;

  final NextUpController? _next = NextUpController.maybe;

  @override
  void initState() {
    super.initState();
    unawaited(_c.load());
    unawaited(_next?.load());
  }

  @override
  void dispose() {
    _scroll.dispose();
    _replay.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future.wait<void>([_c.reload(), ?_next?.load(), ?MyEnquiryCountController.maybe?.refresh()]);
    if (!mounted) return;
    setState(() => _revision++);
    _replay.value++;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: ListingPalette.sunrise.g2,
      onRefresh: _refresh,
      child: SingleChildScrollView(
        key: ExploreHomeBody.scrollKey,
        controller: _scroll,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.only(bottom: BarMetrics.bodyBottomOf(context)),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
            child: _body(),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final next = _next;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [if (next != null) NextUpRail(controller: next), Obx(_content)],
    );
  }

  Widget _content() {
    final home = _c.home.value;
    if (home == null) {
      if (_c.firstLoading.value) return const SeekerHomeSkeleton(key: ExploreHomeBody.skeletonKey);
      if (_c.offline.value) {
        return Padding(
          key: ExploreHomeBody.offlineKey,
          padding: DS.gapInsets(t: 40),
          child: StateCard.error(title: OutingStrings.offlineAction, actionLabel: OutingStrings.retry, onAction: () => _c.load(force: true)),
        );
      }
      if (_c.failed.value) return SeekerRailsErrorCard(key: ExploreHomeBody.errorKey, onRetry: () => _c.load(force: true));
      return const SizedBox.shrink();
    }
    final sections = <Widget>[
      RecommendedRail(people: home.travellers),
      _DestinationsRail(key: ExploreHomeBody.destinationsKey, destinations: home.destinations, revision: _revision),
      PlansRail(title: ExploreStrings.homeTrendingTitle, mode: ExplorePlansMode.trending, items: home.trending),
      LatestEventsRail(events: home.latestEvents),
      RideSquadsRail(rides: home.rideSquads),
      PlansRail(title: ExploreStrings.homeUpcomingTitle, mode: ExplorePlansMode.upcoming, items: home.upcoming),
      const FollowUsCard(),
    ];
    return StaggerHost(
      count: sections.length,
      replay: _replay,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (var i = 0; i < sections.length; i++) StaggerItem(index: i, child: sections[i])],
      ),
    );
  }
}

class _DestinationsRail extends StatelessWidget {
  const _DestinationsRail({super.key, required this.destinations, required this.revision});

  final List<Destination> destinations;
  final int revision;

  @override
  Widget build(BuildContext context) => TripPopularRail(
        key: ValueKey(destinations.isEmpty),
        revision: revision,
        scenic: true,
        title: ExploreStrings.destinationsTitle,
        cities: destinations.isEmpty ? null : [for (final d in destinations) DestinationsStore.tileOf(d)],
        onTileTap: (c) => ExploreNav.openCityPlans(cityKey: c.cityKey, cityName: c.name),
        trailing: RailChevron(title: ExploreStrings.destinationsTitle, onTap: () => ExploreNav.openDestinations()),
      );
}

/// The Instagram card at the end of Explore (and of the Home of seeker-shell non-travellers), unchanged.
class FollowUsCard extends StatelessWidget {
  const FollowUsCard({super.key});

  static Future<void> openInstagram() async {
    final appUri = Uri.parse('instagram://user?username=${AppConstants.instagramUsername}');
    if (!await launchUrl(appUri, mode: LaunchMode.externalApplication)) {
      await launchUrl(Uri.parse('https://www.instagram.com/${AppConstants.instagramUsername}'), mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: DS.gv(14)),
      child: WorkoutCard(
        tone: InstagramLook.tone,
        gradient: InstagramLook.gradient,
        art: ListingArt.camera,
        eyebrow: ExploreStrings.followEyebrow,
        title: ExploreStrings.followTitle,
        ctaLabel: ExploreStrings.followAction,
        minHeight: 112,
        semanticsLabel: ExploreStrings.followSemantics,
        onTap: openInstagram,
      ),
    );
  }
}
