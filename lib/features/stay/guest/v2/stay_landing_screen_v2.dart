import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;
import '../../../../design/extra/stay_photo_card.dart';
import '../../../../models/browse_item.dart';
import '../../../../config/app_routes.dart';
import '../../../../config/app_tabs.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../../controllers/location_controller.dart';
import '../../../../controllers/tab_config_controller.dart';
import '../../../../models/place_result_model.dart';
import '../../../../utils/app_toast.dart';
import '../../../../widgets/location_search_sheet.dart';
import '../../../../widgets/tab_header.dart';
import '../../../jobs/controllers/my_jobs_controller.dart';
import '../../../nearby/card_strings.dart';
import '../../../nearby/controllers/nearby_centre_controller.dart';
import '../../../nearby/nearby_strings.dart';
import '../../../nearby/widgets/nearby_featured_slot.dart';
import '../../../nearby/widgets/nearby_header_strip.dart';
import '../../../nearby/widgets/nearby_state_views.dart';
import '../../../nearby/widgets/place_search_bar.dart';
import '../../setup/stay_flow.dart';
import '../../stay_types_controller.dart';
import '../../../trip/travel_find.dart';
import '../stay_filter_sort_sheet.dart';
import '../stay_navigation.dart';
import 'stay_card_actions.dart';
import 'stay_feed_item.dart';
import 'stay_feed_repository.dart';
import 'stay_landing_controller_v2.dart';

const _kSections = 4;
const _kCardMaxScale = 1.6;
const _kTone = KitTone.stay;

ListingTone get _page => ListingTone.indigo;

void _openMyStays() => Get.toNamed(AppRoutes.myStays);

class StayLandingScreenV2 extends StatefulWidget {
  final bool root;

  final Future<PlaceResult?> Function(BuildContext context, LatLng bias)? pickPlace;
  final StayFeedRepository? repo;
  const StayLandingScreenV2({super.key, this.root = true, this.pickPlace, this.repo});

  @override
  State<StayLandingScreenV2> createState() => _StayLandingScreenV2State();
}

class _StayLandingScreenV2State extends State<StayLandingScreenV2> {
  late final StayLandingControllerV2 _ctrl;
  final _auth = Get.find<AuthController>();
  final _types = StayTypesController.ensure();

  TravelCity? _city;
  String _tag = StayLandingControllerV2.tag;
  bool _picked = false;

  @override
  void initState() {
    super.initState();
    _city = widget.root ? null : TravelCity.from(Get.arguments);
    if (_city != null) _tag = '${StayLandingControllerV2.tag}-city-${identityHashCode(this)}';
    _ctrl = Get.isRegistered<StayLandingControllerV2>(tag: _tag)
        ? Get.find<StayLandingControllerV2>(tag: _tag)
        : Get.put(StayLandingControllerV2(root: widget.root, city: _city, repo: widget.repo), tag: _tag);
    _types.ensureLoaded();
    _ctrl.refreshOwnerStatus();
  }

  @override
  void dispose() {
    Get.delete<StayLandingControllerV2>(tag: _tag);
    // A trip-city list never touched the browsing state unless a place was picked on it.
    if (!widget.root && (_city == null || _picked) && Get.isRegistered<LocationController>()) {
      Get.find<LocationController>().resetBrowsing();
    }
    super.dispose();
  }

  void _viewDetails(StayFeedItem s) => Get.toNamed(AppRoutes.stayDetail, arguments: {'id': s.id});

  Widget _section(int i, Widget child) => StaggerItem(index: i, child: child);

  double get _pushedBottom => MediaQuery.paddingOf(context).bottom + BarMetrics.bodyGap;

  String get _title => Get.find<TabConfigController>().displayNameForIndex(AppTabs.stays, 'Stays');

  String get _subtitle {
    final far = _ctrl.header.value?.farAway ?? false;
    final city = _ctrl.fixedCity.value;
    if (city != null) return far ? NearbyStrings.staysNearestToPlace(city.name) : NearbyStrings.staysNearPlace(city.name);
    return far ? 'Find the nearest stays' : 'Find stays near you';
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.root) {
      final page = _buildPage(_pushedBottom);
      return Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: DesignColors.scaffold,
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
          child: Column(
            children: [
              Obx(() => PlainHeader(title: _title, subtitle: _subtitle, onBack: () => Get.back())),
              Expanded(child: page),
            ],
          ),
        ),
      );
    }
    final page = _buildPage(BarMetrics.bodyBottomOf(context));
    return TabEntrance(
      tab: AppTabs.stays,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: DesignColors.scaffold,
        body: Obx(
          () => TabHeaderFrame(
            title: _title,
            subtitle: _subtitle,
            color: DesignColors.scaffold,
            child: page,
          ),
        ),
      ),
    );
  }

  Widget _buildPage(double bottom) {
    return StaggerHost(
      count: _kSections,
      child: Stack(
        children: [
          RefreshIndicator(
            color: _page.g2,
            onRefresh: _ctrl.pullRefresh,
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                _ctrl.onScrollMetrics(n.metrics);
                return false;
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(child: _section(0, _buildHeader())),
                  SliverToBoxAdapter(child: _section(1, _buildReviewStrip())),
                  SliverToBoxAdapter(child: _section(2, _buildTiles())),
                  SliverToBoxAdapter(child: _section(3, _buildTypeChips())),
                  SliverToBoxAdapter(child: _buildListHeader()),
                  SliverToBoxAdapter(child: _buildFeatured()),
                  _buildBody(),
                  SliverToBoxAdapter(child: _buildFooter(bottom)),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: widget.root ? OverlayInsets.pillBottom(context) : _pushedBottom,
            // The map follows the app's search centre, so it is not offered while the list shows a trip city.
            child: Obx(
              () => _ctrl.fixedCity.value != null
                  ? const SizedBox.shrink()
                  : Center(
                      child: EntranceOnce(
                        index: 3,
                        offset: 24,
                        child: MapPill3D(tone: _page, label: 'Map view', onTap: () => StayNavigation.openMap(inTab: widget.root)),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() => _buildSearchPill();

  Widget _buildSearchPill() {
    final margin = EdgeInsets.symmetric(horizontal: DS.s(16), vertical: DS.gv(10));
    return Obx(() {
      final city = _ctrl.fixedCity.value;
      if (city == null) return PlaceSearchBar(margin: margin);
      return PlaceSearchBarView(label: city.name, margin: margin, onTap: () => _pickOverCity(city), onClear: _ctrl.dropFixedCity);
    });
  }

  Future<void> _pickOverCity(TravelCity city) async {
    try {
      final bias = LatLng(city.lat, city.lng);
      final PlaceResult? p = widget.pickPlace != null
          ? await widget.pickPlace!(context, bias)
          : await LocationSearchSheet.show(context, bias: bias, palette: templateModulePalette);
      if (p == null || !mounted) return;
      _picked = true;
      _ctrl.fixedCity.value = null;
      NearbyCentreController.to.setPin(p.latLng, p.name);
    } catch (_) {
      AppToast.error(NearbyStrings.searchFailed);
    }
  }

  Widget _buildReviewStrip() {
    return Obx(() {
      final pending = _auth.staysEnabled && _auth.user.value?.stayStatus == 'PendingReview';
      if (!pending) return const SizedBox.shrink();
      return WideCard(kind: WideKind.slim, tone: ListingTone.cF, art: ListingArt.clipboard, title: 'Under review', subtitle: 'We will notify you');
    });
  }

  Future<void> _postJob() async {
    final result = await Get.toNamed(AppRoutes.postJob);
    if (result == true) MyJobsController.invalidateList();
  }

  Widget _tile({required String title, required String sub, required String art, required ListingTone tone, required VoidCallback onTap, bool plus = false, double? width}) =>
      MealsCardV(width: width, tone: tone, art: art, title: title, description: sub, goIcon: plus ? Icons.add : Icons.arrow_forward, onTap: onTap, semanticsLabel: title);

  Widget _buildTiles() {
    return Obx(() {
      if (!_auth.staysEnabled) return const SizedBox.shrink();
      final List<Widget> tiles;
      final w2 = ((MediaQuery.sizeOf(context).width - 20) / 2).clamp(DS.s(120.0), DS.s(160.0));
      if (_auth.user.value?.stayStatus == 'Approved') {
        tiles = [
          _tile(title: 'My Stays', sub: 'Your listings', art: ListingArt.hotel, tone: ListingTone.cE, onTap: _openMyStays),
          if (_auth.jobsEnabled) ...[
            _tile(title: 'Post a Job', sub: 'Hire staff', art: ListingArt.clipboard, tone: ListingTone.cA, onTap: _postJob, plus: true),
            _tile(title: 'My Jobs', sub: 'Your job posts', art: ListingArt.luggage, tone: ListingTone.cD, onTap: () => Get.toNamed(AppRoutes.myJobs)),
          ],
        ];
      } else {
        final draft = _auth.user.value?.stayStatus == 'Draft';
        tiles = [
          _tile(
            title: draft ? 'Continue setup' : 'Add Stay',
            sub: draft ? 'Finish your stay' : 'List your stay',
            art: draft ? ListingArt.clipboard : ListingArt.hotel,
            tone: ListingTone.cE,
            onTap: StayFlow.start,
            plus: !draft,
            width: w2,
          ),
          _tile(title: 'My Stays', sub: 'Your listings', art: ListingArt.stay, tone: ListingTone.cA, onTap: _openMyStays, width: w2),
        ];
      }
      return Padding(
        padding: EdgeInsets.only(top: DS.gv(4)),
        child: MealsRail(children: tiles),
      );
    });
  }

  Widget _buildTypeChips() {
    return Obx(() {
      final types = _types.types;
      final selected = _ctrl.selectedStayTypeId.value;
      return PlainChipLine(
        children: [
          for (var i = 0; i <= types.length; i++)
            () {
              final String? id = i == 0 ? null : types[i - 1].id;
              return ChoicePill(
                tone: _page,
                label: i == 0 ? 'All' : types[i - 1].name,
                height: 40,
                selected: selected == id,
                onTap: () => _ctrl.setStayType(id),
              );
            }(),
        ],
      );
    });
  }

  Widget _buildListHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Obx(() {
          final centre = NearbyCentreController.to;
          centre.centreVersion.value;
          final pin = _ctrl.fixedCity.value?.name ?? (centre.hasPin ? centre.pinLabel : null);
          final far = _ctrl.header.value?.farAway ?? false;
          final title = pin == null ? (far ? NearbyStrings.staysNearest : NearbyStrings.staysNear) : (far ? NearbyStrings.staysNearestToPlace(pin) : NearbyStrings.staysNearPlace(pin));
          return Padding(
            padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(28), DS.s(18), DS.gv(10)),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: DS.gh(10),
              runSpacing: DS.gv(10),
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: Ink3D.text(18, FontWeight.w600, Ink3D.body, letterSpacing: 0.4, height: 1.3)),
                ),
                _buildFilterButton(),
              ],
            ),
          );
        }),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: DS.s(18)),
          child: Obx(() {
            final centre = NearbyCentreController.to;
            centre.centreVersion.value;
            return NearbyHeaderStrip(header: _ctrl.header.value, hasPin: _ctrl.fixedCity.value != null || centre.hasPin);
          }),
        ),
      ],
    );
  }

  Widget _buildFilterButton() {
    return Obx(() {
      final active = _ctrl.selectedMeals.value != null || _ctrl.selectedStayTypeId.value != null || _ctrl.sortBy.value != StayLandingControllerV2.defaultSort;
      return ListingFilterChip(
        tone: _page,
        label: 'Filter & Sort',
        selected: false,
        icon: Icons.sort_rounded,
        dot: active,
        onTap: () => StayFilterSortSheet.show(context, controller: _ctrl),
      );
    });
  }

  Widget _card(StayFeedItem s, int index) {
    final b = s.item;
    final offer = s.offer;
    final pct = offer?.percent;
    return MediaQuery.withClampedTextScaling(
      key: ValueKey(b.id),
      maxScaleFactor: _kCardMaxScale,
      child: Obx(() => StayPhotoCard(
        palette: ListingPalette.indigo,
        banner: CalmCard.stayAt(index),
        photoUrl: b.thumbnailUrl,
        featured: b.isFeatured,
        title: b.title,
        place: b.locationLabel,
        chips: [for (final f in b.facts.take(3)) f.label],
        price: offer != null ? BrowseItem.inr(offer.offerPerNight) : b.priceValue,
        unit: b.priceUnit,
        caption: b.priceUnit.isEmpty ? null : CardStrings.from,
        was: offer != null ? BrowseItem.inr(offer.oldPerNight) : null,
        offTag: s.priceChip?.text ?? (pct != null ? CardStrings.percentOff(pct) : null),
        address: CardStrings.addressFor(s.distance),
        actions: stayContactActions(context, s.id),
        onTap: () => _viewDetails(s),
      )),
    );
  }

  Widget _buildFeatured() {
    return Obx(() {
      final f = _ctrl.featured.toList();
      return NearbyFeaturedSlot<StayFeedItem>(items: f, builder: (context, s) => _card(s, 0));
    });
  }

  bool get _filtered => _ctrl.selectedMeals.value != null || _ctrl.selectedStayTypeId.value != null;

  Widget _buildBody() {
    return Obx(() {
      final items = _ctrl.sorted(_ctrl.items.toList());
      if (items.isEmpty) {
        if (_ctrl.isLoading.value) return _buildSkeleton();
        if (_ctrl.loadFailed.value) {
          return SliverToBoxAdapter(
            child: NearbyError(onRetry: _ctrl.retry, tone: _page),
          );
        }
        if (_ctrl.featured.isEmpty) {
          return SliverToBoxAdapter(
            child: _filtered
                ? NearbyEmpty(title: 'No stays found', body: 'Try other filters or a different location', tone: _page)
                : NearbyEmpty(title: NearbyStrings.staysEmptyTitle, body: NearbyStrings.staysEmptyBody, tone: _page),
          );
        }
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (_, i) => _card(items[i], i),
          childCount: items.length,
          addAutomaticKeepAlives: false,
        ),
      );
    });
  }

  Widget _buildSkeleton() {
    return SliverList(
      delegate: SliverChildBuilderDelegate((_, i) => const WideCardSkeleton(kind: WideKind.photo), childCount: 4),
    );
  }

  Widget _buildFooter(double bottom) {
    return Obx(() {
      Widget child = const SizedBox.shrink();
      if (_ctrl.isLoadingMore.value) {
        child = Center(child: KitDots(color: _page.g2));
      } else if (_ctrl.loadMoreFailed.value) {
        child = Center(
          child: TextLink(label: "Couldn't load more. Tap to retry", onTap: _ctrl.loadNextPage, tone: _kTone),
        );
      } else if (_ctrl.isThin) {
        child = const NearbyThin();
      }
      return Padding(
        padding: EdgeInsets.only(top: DS.gv(12), bottom: bottom + DS.s(64) + (_ctrl.items.isEmpty || _ctrl.isThin ? DS.s(96) : 0)),
        child: child,
      );
    });
  }
}
