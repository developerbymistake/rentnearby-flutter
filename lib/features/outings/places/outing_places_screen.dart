import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../config/paging_strings.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/spot_photo_url.dart';
import '../../../widgets/paged_footer.dart';
import '../../trip/controllers/trip_spots_controller.dart';
import '../../trip/models/trip_spot_category.dart';
import '../../trip/models/trip_spot_model.dart';
import '../../trip/widgets/trip_spot_detail_sheet.dart';
import '../../trip/widgets/trip_spot_row.dart';
import '../controllers/outing_page_controller.dart';
import '../controllers/outing_places_controller.dart';
import '../data/outing_repository.dart';
import '../list/outing_filter_chips.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import '../page/outing_page_strings.dart';
import '../page/sections/outing_section_card.dart';

/// Frame 12 "Add places": the city's places with the Add / Added pill and category chips (the adding mode of the old
/// spots screen, without day split); "Done · N places" adds the picks to the plan and goes back.
class OutingPlacesScreen extends StatefulWidget {
  const OutingPlacesScreen({super.key, required this.tripId, this.cityKey, this.spots, this.day});

  final String tripId;
  final int? cityKey;

  /// The day the picks go to (opened from the days board); null = no day.
  final int? day;

  /// Tests pass a spots controller with a fake repository.
  final TripSpotsController? spots;

  static const Key doneKey = ValueKey('outing_places_done');
  static const Key emptyKey = ValueKey('outing_places_screen_empty');
  static const Key errorKey = ValueKey('outing_places_screen_error');
  static const Key loadingKey = ValueKey('outing_places_screen_loading');

  static Key rowKey(String spotId) => ValueKey('outing_add_place_$spotId');

  @override
  State<OutingPlacesScreen> createState() => _OutingPlacesScreenState();
}

class _OutingPlacesScreenState extends State<OutingPlacesScreen> {
  late final OutingPlacesController _places = OutingPlacesController.acquire(widget.tripId);
  TripSpotsController? _spots;
  String? _spotsTag;
  int? _cityKey;
  bool _cityFailed = false;

  @override
  void initState() {
    super.initState();
    if (_places.state.value == PlacesLoad.idle) unawaited(_places.load());
    _cityKey = widget.cityKey ?? OutingPageController.of(widget.tripId)?.card?.city.key;
    if (_cityKey != null) {
      _attach(_cityKey!);
    } else {
      unawaited(_findCity());
    }
  }

  Future<void> _findCity() async {
    final r = await OutingRepository.instance.page(widget.tripId);
    if (!mounted) return;
    final key = r.valueOrNull?.card.city.key;
    if (key == null) {
      setState(() => _cityFailed = true);
      return;
    }
    setState(() => _attach(key));
  }

  void _attach(int cityKey) {
    _cityKey = cityKey;
    _cityFailed = false;
    final existing = _places.items.map((p) => p.spotId).toSet();
    final tag = 'outing-places-spots-${widget.tripId}';
    _spotsTag = tag;
    _spots = Get.isRegistered<TripSpotsController>(tag: tag)
        ? Get.find<TripSpotsController>(tag: tag)
        : Get.put(widget.spots ?? TripSpotsController(cityKey, existingIds: existing), tag: tag);
    final s = _spots!;
    s.limit.value = OutingPlacesController.maxPlaces - existing.length;
  }

  @override
  void dispose() {
    final tag = _spotsTag;
    if (tag != null && Get.isRegistered<TripSpotsController>(tag: tag)) Get.delete<TripSpotsController>(tag: tag);
    unawaited(OutingPlacesController.release(widget.tripId));
    super.dispose();
  }

  bool _added(String id) => _places.items.any((p) => p.spotId == id);

  void _toggle(TripSpotModel s) {
    final c = _spots!;
    if (_added(s.id)) return;
    if (c.selected.contains(s.id)) {
      c.selected.remove(s.id);
      return;
    }
    if (c.atLimit || _places.items.length + c.selected.length >= OutingPlacesController.maxPlaces) {
      AppToast.info(OutingStrings.placesCap(OutingKind.plan));
      return;
    }
    c.selected.add(s.id);
  }

  void _done() {
    final c = _spots;
    if (c != null) {
      final picked = [
        for (final s in c.items)
          if (c.selected.contains(s.id))
            OutingPlace(spotId: s.id, name: s.displayName ?? s.name, category: TripSpotCategory.label(s.category), latitude: s.latitude, longitude: s.longitude, imageUrl: s.imageUrl, day: widget.day),
      ];
      if (!_places.addAll(picked)) return;
      unawaited(_places.flush());
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.plan;
    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      resizeToAvoidBottomInset: false,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: OutingLook.pageGradient()),
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FlowHeader(tone: tone, title: OutingPageStrings.addPlaces, large: true),
                  Expanded(child: _body(tone)),
                  PinnedFooter(
                    child: Obx(() {
                      final n = _spots?.selected.length ?? 0;
                      return FlowCta(key: OutingPlacesScreen.doneKey, label: OutingStrings.donePlaces(n), tone: tone, onNext: _done);
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(ListingTone tone) {
    final c = _spots;
    if (c == null) {
      if (_cityFailed) {
        return Center(
          key: OutingPlacesScreen.errorKey,
          child: StateCard.error(title: OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: () {
            setState(() => _cityFailed = false);
            _findCity();
          }),
        );
      }
      return _loading();
    }
    return Obx(() {
      final items = c.visible;
      _places.items.length;
      c.selected.length;
      if (items.isEmpty && c.isLoading.value) return _loading();
      if (items.isEmpty && (c.loadFailed.value || c.offline.value)) {
        return Center(
          key: OutingPlacesScreen.errorKey,
          child: StateCard.error(
            title: c.offline.value ? OutingStrings.offlineAction : OutingStrings.failed,
            actionLabel: OutingStrings.retry,
            onAction: c.load,
          ),
        );
      }
      // "No places" only for a city with none: a picked category may still be on a later page.
      if (c.items.isEmpty && !c.hasMore.value) {
        final city = OutingPageController.of(widget.tripId)?.card?.city.name ?? c.cityName.value;
        return Padding(
          key: OutingPlacesScreen.emptyKey,
          padding: DS.gapInsets(l: 30, t: 60, r: 30),
          child: Column(
            children: [
              Text(OutingStrings.noSpotsTitle(city), textAlign: TextAlign.center, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              Gap.v(6),
              Text(OutingStrings.noSpotsLine, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
            ],
          ),
        );
      }
      final cats = c.categories;
      final loadingMore = c.isLoadingMore.value;
      final moreFailed = c.moreFailed.value && c.hasMore.value;
      return PagedScrollTrigger.custom(
        onNearEnd: () {
          if (!c.moreFailed.value) unawaited(c.loadMore());
        },
        lists: [c.items],
        child: CustomScrollView(
        slivers: [
          if (cats.length > 1)
            SliverToBoxAdapter(
              child: Padding(
                padding: DS.gapInsets(l: 20, t: 20, r: 20, b: 14),
                child: OutingFilterChips(
                  singleLine: true,
                  tone: tone,
                  picks: [
                    const QuickPick(id: '', label: OutingStrings.all),
                    for (final k in cats) QuickPick(id: k, label: TripSpotCategory.label(k)),
                  ],
                  selectedId: c.filter.value ?? '',
                  onPick: (p) => c.setFilter(p.id.isEmpty ? null : p.id),
                ),
              ),
            ),
          SliverPadding(
            padding: DS.gapInsets(l: 20, t: cats.length > 1 ? 0 : 20, r: 20, b: 16),
            sliver: SliverList.builder(
              itemCount: items.length,
              addAutomaticKeepAlives: false,
              itemBuilder: (context, i) => _row(items[i], tone, c),
            ),
          ),
          if (loadingMore || moreFailed) SliverToBoxAdapter(child: _tail(c, tone, failed: moreFailed && !loadingMore)),
        ],
        ),
      );
    });
  }

  Widget _tail(TripSpotsController c, ListingTone tone, {required bool failed}) => Padding(
        padding: DS.gapInsets(t: 4, b: 16),
        child: Center(
          child: failed
              ? TextLink(label: PagingStrings.loadMoreFailed, onTap: c.retryMore)
              : TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4)),
        ),
      );

  Widget _loading() => ListView(
        key: OutingPlacesScreen.loadingKey,
        padding: DS.gapInsets(l: 20, t: 20, r: 20),
        physics: const NeverScrollableScrollPhysics(),
        children: [for (var i = 0; i < 4; i++) Padding(padding: DS.gapInsets(b: 12), child: SkeletonBox(height: DS.s(80), borderRadius: DS.circular(18)))],
      );

  Widget _row(TripSpotModel s, ListingTone tone, TripSpotsController c) {
    final added = _added(s.id);
    final picked = added || c.selected.contains(s.id);
    final thumb = ClipRRect(
      borderRadius: DS.circular(14),
      child: SizedBox(width: DS.s(56), height: DS.s(56), child: TripSpotMedia(spot: s, size: SpotPhotoSize.square)),
    );
    return Padding(
      key: OutingPlacesScreen.rowKey(s.id),
      padding: DS.gapInsets(b: 12),
      child: TallRow(
        tone: tone,
        title: s.displayName ?? s.name,
        sub: TripSpotCategory.label(s.category),
        leading: thumb,
        semanticsLabel: '${s.displayName ?? s.name}, ${picked ? OutingStrings.added : OutingStrings.add}',
        onTap: () => TripSpotDetailSheet.show(context, spot: s, selected: picked, locked: added, onToggle: added ? null : () => _toggle(s), cityKey: _cityKey),
        trailing: OutingPill(
          label: picked ? OutingStrings.added : OutingPageStrings.addShort,
          tone: tone,
          filled: picked,
          onTap: added ? () {} : () => _toggle(s),
        ),
      ),
    );
  }
}
