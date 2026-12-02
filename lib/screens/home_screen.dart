import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../controllers/home_controller.dart';
import '../design/design.dart';
import '../config/app_tabs.dart';
import '../features/explore/home/explore_home_body.dart';
import '../features/explore/home/explore_home_controller.dart';
import '../features/explore/home/explore_search_pill.dart';
import '../features/seeker_home/seeker_home_parts.dart';
import '../features/seeker_home/strings/seeker_home_strings.dart';
import '../widgets/home_hero_carousel.dart';
import '../widgets/tab_header.dart';

/// Home tab root. A traveller gets Explore (pinned search pill + `ExploreHomeBody`); a seeker-shell non-traveller
/// keeps the owner carousel and the Instagram card, with no traveller call.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _auth = Get.find<AuthController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ListingPalette.sunrise.page,
      body: TabEntrance(
        tab: AppTabs.home,
        child: Obx(() {
          final name = _auth.profileName.value.trim();
          final firstName = name.isNotEmpty ? name.split(' ').first : SeekerHomeStrings.greetingFallbackName;
          final traveller = _auth.canUseTravellerFeatures;
          return TabHeaderFrame(
            title: SeekerHomeStrings.greeting(firstName),
            subtitle: SeekerHomeStrings.whereToNext,
            color: ListingPalette.sunrise.page,
            child: traveller ? const _ExploreHome() : const _OwnerHome(),
          );
        }),
      ),
    );
  }
}

class _ExploreHome extends StatelessWidget {
  const _ExploreHome();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ExploreSearchPill(),
        Expanded(child: ExploreHomeBody(controller: ExploreHomeController.to)),
      ],
    );
  }
}

class _OwnerHome extends StatefulWidget {
  const _OwnerHome();

  @override
  State<_OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<_OwnerHome> {
  static const int _sections = 3;
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<int> _replay = ValueNotifier<int>(0);
  final _home = Get.find<HomeController>();

  @override
  void dispose() {
    _scroll.dispose();
    _replay.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _home.reload();
    if (mounted) _replay.value++;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: ListingPalette.sunrise.g2,
      onRefresh: _refresh,
      child: SingleChildScrollView(
        controller: _scroll,
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        padding: EdgeInsets.only(bottom: BarMetrics.bodyBottomOf(context)),
        child: StaggerHost(
          count: _sections,
          replay: _replay,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const StaggerItem(index: 0, child: HomeHeroCarousel()),
              StaggerItem(index: 1, child: _errorArea()),
              const StaggerItem(index: 2, child: FollowUsCard()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _errorArea() {
    return Obx(() {
      final failed = _home.railsFailedNoCopy && !_home.anyRailLoading;
      return failed ? SeekerRailsErrorCard(onRetry: _home.reload) : const SizedBox.shrink();
    });
  }
}
