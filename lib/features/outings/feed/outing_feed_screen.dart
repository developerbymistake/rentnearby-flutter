import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../config/error_messages.dart';
import '../../../controllers/location_controller.dart';
import '../../../design/design.dart';
import '../../trip/widgets/hub/hub_art.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import '../controllers/outing_feed_controller.dart';
import '../list/outing_filter_chips.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_strings.dart';
import '../page/outing_page_strings.dart';
import '../page/page_seams.dart';
import 'feed_card.dart';
import 'feed_row.dart';
import 'travel_mode_city_sheet.dart';

/// F1 public feed (plans of every city, events of one city) and T1 (free user: own city, other cities locked behind
/// one Plus banner). Rows are built lazily; a viewer change rebuilds one card only.
class OutingFeedScreen extends StatefulWidget {
  const OutingFeedScreen({super.key, this.controller, this.point});

  final OutingFeedController? controller;

  /// Tests pass the device point instead of the location controller.
  final GeoPoint? point;

  static const Key chipsKey = ValueKey('feed_chips');
  static const Key cityLineKey = ValueKey('feed_city_line');
  static const Key emptyKey = ValueKey('feed_empty');
  static const Key errorKey = ValueKey('feed_error');
  static const Key loadingKey = ValueKey('feed_loading');
  static const Key locationKey = ValueKey('feed_location');
  static const Key lockedKey = ValueKey('feed_locked_city');
  static const Key plusBannerKey = ValueKey('feed_plus_banner');

  static Key cardKey(String tripId) => ValueKey('feed_card_$tripId');

  @override
  State<OutingFeedScreen> createState() => _OutingFeedScreenState();
}

class _OutingFeedScreenState extends State<OutingFeedScreen> {
  late final OutingFeedController _c;
  final _scroll = ScrollController();

  static const _chipIds = ['all', 'plan', 'event'];

  @override
  void initState() {
    super.initState();
    final given = widget.controller;
    final chip = OutingNav.args()['chip'];
    final initial = chip == 'event' ? FeedChip.events : (chip == 'plan' ? FeedChip.plans : FeedChip.all);
    _c = given ?? OutingFeedController(initial: initial);
    _scroll.addListener(_onScroll);
    _c.onPlusRequired = (_) {
      if (mounted) PageSeams.travelModePlus(context);
    };
    unawaited(_c.open());
    unawaited(_c.rememberCity(widget.point ?? _devicePoint()));
  }

  GeoPoint? _devicePoint() {
    if (!Get.isRegistered<LocationController>()) return null;
    final at = Get.find<LocationController>().userLocation.value;
    return at == null ? null : GeoPoint(latitude: at.latitude, longitude: at.longitude);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _scroll.position;
    if (p.maxScrollExtent > 0 && p.pixels >= p.maxScrollExtent - DS.s(600)) _c.loadMore();
  }

  Future<void> _city() async {
    if (!_c.travelModeOn) {
      await PageSeams.travelModePlus(context);
      return;
    }
    final picked = await TravelModeCitySheet.show(context, homeCity: _c.homeCity?.name);
    if (picked != null && mounted) await _c.pickTravelCity(picked);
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
                onRefresh: _c.refresh,
                child: CustomScrollView(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverToBoxAdapter(
                      child: SafeArea(
                        bottom: false,
                        child: FlowHeader(tone: OutingLook.plan, title: OutingStrings.feedTitle, subtitle: OutingStrings.feedSubtitle, large: true),
                      ),
                    ),
                    SliverToBoxAdapter(child: Obx(_chips)),
                    Obx(_list),
                    SliverToBoxAdapter(child: Obx(_tail)),
                    SliverToBoxAdapter(child: SizedBox(height: DS.s(24) + MediaQuery.paddingOf(context).bottom)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _chips() {
    final chip = _c.chip.value;
    final city = _c.eventsCity?.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          key: OutingFeedScreen.chipsKey,
          padding: DS.gapInsets(l: 20, t: 12, r: 20, b: 4),
          child: OutingFilterChips(
            singleLine: true,
            tone: OutingLook.plan,
            picks: const [
              QuickPick(id: 'all', label: OutingStrings.chipAll),
              QuickPick(id: 'plan', label: OutingStrings.chipPlans),
              QuickPick(id: 'event', label: OutingStrings.chipEvents),
            ],
            selectedId: _chipIds[chip.index],
            onPick: (p) => _c.setChip(FeedChip.values[_chipIds.indexOf(p.id)]),
          ),
        ),
        if (chip == FeedChip.events && city != null) _CityLine(key: OutingFeedScreen.cityLineKey, city: city, onTap: _city),
      ],
    );
  }

  Widget _list() {
    final items = _c.items;
    final st = _c.state;
    if (items.isEmpty) return SliverToBoxAdapter(child: _state(st));
    return SliverPadding(
      padding: DS.gapInsets(l: 20, t: 12, r: 20),
      sliver: SliverList.builder(
        itemCount: items.length,
        addAutomaticKeepAlives: false,
        itemBuilder: (context, i) {
          final o = items[i];
          return Padding(
            key: OutingFeedScreen.cardKey(o.tripId),
            padding: DS.gapInsets(b: 12),
            child: FeedRow(outing: o, onTap: () => OutingNav.openPage(o.tripId)),
          );
        },
      ),
    );
  }

  Widget _tail() {
    final failed = _c.moreFailed && _c.items.isNotEmpty;
    final more = !failed && _c.hasMore && _c.items.isNotEmpty;
    final lockedCities = _c.chip.value == FeedChip.events && !_c.travelModeOn && _c.state != FeedLoad.locationRequired && _c.state != FeedLoad.loading;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (more) Padding(padding: DS.gapInsets(t: 4), child: Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4)))),
        if (failed) Padding(padding: DS.gapInsets(t: 4), child: Center(child: TextLink(label: ErrorMessages.couldNotLoadMore, onTap: _c.retryMore))),
        if (lockedCities) ...[
          Padding(
            padding: DS.gapInsets(l: 22, t: 6, r: 22, b: 8),
            child: Text(OutingStrings.otherCities, style: Ink3D.text(11.5, FontWeight.w700, Ink3D.grey, letterSpacing: 0.8)),
          ),
          Padding(
            key: OutingFeedScreen.lockedKey,
            padding: DS.sym(h: 20),
            child: FeedLockedCard(onTap: () => PageSeams.travelModePlus(context)),
          ),
          Padding(key: OutingFeedScreen.plusBannerKey, padding: DS.gapInsets(l: 20, t: 14, r: 20), child: _PlusBanner(onTap: () => PageSeams.travelModePlus(context))),
        ],
      ],
    );
  }

  Widget _state(FeedLoad st) {
    switch (st) {
      case FeedLoad.loading || FeedLoad.idle:
        return Padding(
          key: OutingFeedScreen.loadingKey,
          padding: DS.gapInsets(l: 20, t: 12, r: 20),
          child: Column(children: [
            for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.v(14), SkeletonBox(height: DS.s(170), borderRadius: DS.circular(22))],
          ]),
        );
      case FeedLoad.failed || FeedLoad.offline:
        return Padding(
          key: OutingFeedScreen.errorKey,
          padding: DS.gapInsets(t: 40),
          child: StateCard.error(
            title: st == FeedLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
            actionLabel: OutingStrings.retry,
            onAction: _c.refresh,
          ),
        );
      case FeedLoad.locationRequired:
        return Padding(
          key: OutingFeedScreen.locationKey,
          padding: DS.gapInsets(l: 30, t: 50, r: 30),
          child: Column(children: [
            ExcludeSemantics(child: Art3D(asset: ListingArt.roundPushpin, size: 96, shadowOffset: const Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.22)),
            Gap.v(10),
            Text(OutingStrings.locationForEvents, textAlign: TextAlign.center, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          ]),
        );
      case FeedLoad.ready:
        final kind = switch (_c.chip.value) { FeedChip.plans => OutingKind.plan, FeedChip.events => OutingKind.event, FeedChip.all => null };
        return Padding(
          key: OutingFeedScreen.emptyKey,
          padding: DS.gapInsets(l: 30, t: 50, r: 30, b: 8),
          child: Column(children: [
            const ExcludeSemantics(child: Art3D(asset: HubArt.buddies, size: 150, shadowOffset: Offset(4, 6), shadowBlur: 5, shadowAlpha: 0.22)),
            Gap.v(10),
            Text(OutingStrings.feedEmpty(kind), textAlign: TextAlign.center, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          ]),
        );
    }
  }
}

/// "Events in <city>  Change" under the filters of the Events tab; a tap opens Travel mode.
class _CityLine extends StatelessWidget {
  const _CityLine({super.key, required this.city, required this.onTap});

  final String city;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final link = ListingTone.indigo.text;
    return Semantics(
      button: true,
      label: '${OutingStrings.eventsIn}$city. ${OutingStrings.changeCity}',
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(40)),
          padding: DS.gapInsets(l: 20, t: 10, r: 20, b: 4),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: OutingStrings.eventsIn,
                    children: [TextSpan(text: city, style: Ink3D.text(13.5, FontWeight.w700, Ink3D.title, letterSpacing: 0))],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Ink3D.text(13.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0),
                ),
              ),
              Gap.h(8),
              Text(OutingStrings.changeCity, style: Ink3D.text(13.5, FontWeight.w700, link, letterSpacing: 0)),
              Icon(Icons.chevron_right_rounded, size: DS.s(18), color: link),
            ],
          ),
        ),
      ),
    );
  }
}

/// T1 Plus banner (mock `.ban`): dark card, gold title, one line, Get Plus.
class _PlusBanner extends StatelessWidget {
  const _PlusBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gold = ListingPalette.sunrise.g1;
    return Semantics(
      button: true,
      label: '${OutingStrings.travelMode}. ${OutingPageStrings.travelModeSub}. ${OutingStrings.getPlus}',
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Container(
          padding: DS.sym(h: 16, v: 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [DesignColors.brandNavy, Color.lerp(DesignColors.brandNavy, Colors.black, 0.45)!]),
            borderRadius: DS.circular(18),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(OutingStrings.travelMode, style: Ink3D.text(15, FontWeight.w700, gold, letterSpacing: 0)),
                    Text(OutingPageStrings.travelModeSub, style: Ink3D.text(12.5, FontWeight.w400, Colors.white, letterSpacing: 0)),
                  ],
                ),
              ),
              Gap.h(10),
              Container(
                padding: DS.sym(h: 14, v: 6),
                decoration: BoxDecoration(color: gold, borderRadius: DS.circular(16)),
                child: Text(OutingStrings.getPlus, style: Ink3D.text(12.5, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
