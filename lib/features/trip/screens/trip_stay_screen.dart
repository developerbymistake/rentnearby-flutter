import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/widgets/trip_ui.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_routes.dart';
import '../../../models/browse_item.dart';
import '../../../widgets/listing_contact_actions.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/dates/outing_travel.dart';
import '../../outings/dates/stay_ask_strings.dart';
import '../../outings/dates/travel_details_gate.dart';
import '../../outings/dates/travel_strings.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_strings.dart';
import '../../stay/models/stay_nearby_model.dart';
import '../controllers/trip_enquiry_controller.dart';
import '../controllers/trip_supply_controller.dart';
import '../models/trip_enquiry_model.dart';
import '../trip_navigation.dart';
import '../trip_strings_enquiry_simple.dart';
import '../trip_strings_fin_b1.dart';
import '../trip_strings_v2_find.dart';
import '../utils/trip_clock.dart';
import '../utils/trip_format.dart';
import '../widgets/hub/hub_art.dart';
import '../widgets/trip_status.dart';
import '../widgets/trip_stay_row.dart';
import 'trip_stay_enquiry_sheet.dart';

/// Find stay (frames 14g CASE A, 14i CASE B) in the Stays green theme with the tent: the city's stays ranked by the
/// centre or by the plan's places, the existing stay card (Call, Ask) and "Night by night". Args: `{tripId, split?,
/// nearLat?, nearLng?}`.
class TripStayScreen extends StatefulWidget {
  const TripStayScreen({super.key, this.tripId, this.split, this.nearLat, this.nearLng, this.today});

  final String? tripId;
  final bool? split;
  final double? nearLat;
  final double? nearLng;
  final DateTime? today;

  static const Key nightByNightKey = ValueKey('stay_night_by_night');
  static const Key sortedKey = ValueKey('stay_sorted_by_places');
  static const Key repliesKey = ValueKey('stay_replies');
  static const Key emptyKey = ValueKey('stay_empty');
  static const Key errorKey = ValueKey('stay_error');

  @override
  State<TripStayScreen> createState() => _TripStayScreenState();
}

class _TripStayScreenState extends State<TripStayScreen> {
  static const int _nightPreview = 3;

  final TripSupplyController _supply = TripSupplyController.to;
  final TripEnquiryController _enq = TripEnquiryController.to;
  final _split = false.obs;
  final _expanded = <DateTime>{}.obs;
  late final String? _tripId;
  OutingTravel? _travel;
  OutingFailure? _failure;
  bool _datesAsked = false;

  ListingTone get _tone => OutingLook.stays;

  DateTime get _today => TripClock.dateOnly(widget.today ?? TripClock.today());

  @override
  void initState() {
    super.initState();
    final a = Get.arguments is Map ? Get.arguments as Map : const {};
    final id = widget.tripId ?? a['tripId'];
    _tripId = id is String && id.isNotEmpty ? id : null;
    _split.value = widget.split ?? a['split'] == true;
    final lat = widget.nearLat ?? (a['nearLat'] as num?)?.toDouble();
    final lng = widget.nearLng ?? (a['nearLng'] as num?)?.toDouble();
    _supply.setNear(lat, lng);
    unawaited(_load());
  }

  Future<void> _load({bool force = false}) async {
    final id = _tripId;
    if (id == null) {
      setState(() => _failure = const OutingNotFound(OutingErrorTypes.tripNotFound, 404));
      return;
    }
    setState(() => _failure = null);
    final r = await OutingTravel.load(id, force: force);
    if (!mounted) return;
    final t = r.valueOrNull;
    if (t != null && !t.hasDates && !t.isEvent && !_datesAsked) {
      _datesAsked = true;
      final saved = await TravelDetailsGate.open(id, TravelPurpose.stay);
      if (!mounted) return;
      if (saved == true) return _load(force: true);
      Get.back<void>();
      return;
    }
    setState(() {
      _travel = t;
      _failure = r.failureOrNull;
    });
    if (t == null) return;
    unawaited(_enq.loadTripRows(id));
    await _supply.ensureStays(t, window: StayWindow.of(t.start, t.end, _today));
  }

  StayWindow? get _window {
    final t = _travel;
    return t == null ? null : StayWindow.of(t.start, t.end, _today);
  }

  String _subtitle(OutingTravel t) {
    final w = _window;
    if (w == null || w.isEmpty) return OutingStrings.staysIn(t.city.name);
    return StayAskStrings.subtitle(w.nights, w.checkIn, w.checkOut, t.adults, t.children);
  }

  Map<String, TripEnquiryModel> _askedOf(Iterable<TripEnquiryModel> rows, {DateTime? night}) => {
        for (final e in [...rows].reversed)
          if (e.isOpen && (night == null || TripEnquiryRulesView.covers(e, night))) e.listingId: e,
      };

  List<StayNearbyModel> _pinned(List<StayNearbyModel> shown, Map<String, TripEnquiryModel> asked) {
    final seen = {for (final s in shown) s.id};
    final loaded = {for (final s in _supply.stays) s.id: s};
    final out = <StayNearbyModel>[];
    for (final e in asked.values) {
      if (!seen.add(e.listingId)) continue;
      out.add(loaded[e.listingId] ??
          StayNearbyModel(
            id: e.listingId,
            name: e.listingName,
            latitude: e.listingLatitude ?? 0,
            longitude: e.listingLongitude ?? 0,
            distanceKm: 0,
            isActive: true,
          ));
    }
    return out;
  }

  static String _ago(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t.toLocal());
    if (d.inMinutes < 60) return '${d.inMinutes < 1 ? 1 : d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  static String? _askedLine(TripEnquiryModel? e) {
    if (e == null) return null;
    final offer = e.openOffer;
    return switch (e.display) {
      TripDisplayStatus.asked when e.isQuiet => TripStringsEnq.quietLine(_ago(e.createdAt)),
      TripDisplayStatus.asked => TripStringsFinB1.askedWaiting(_ago(e.createdAt)),
      TripDisplayStatus.offered when offer != null => TripStringsFinB1.offeredTotal(BrowseItem.inr(offer.total)),
      _ => null,
    };
  }

  Widget _row(OutingTravel t, StayNearbyModel s, DateTime checkIn, DateTime checkOut, TripEnquiryModel? asked, int index) {
    final nights = TripClock.daysBetween(checkIn, checkOut);
    final detailArgs = <String, dynamic>{'distanceKm': s.distanceKm, 'fromTrip': true, 'checkIn': StayWindow.iso(checkIn), 'nights': nights};
    return Obx(() => TripStayRow(
          key: ValueKey('${s.id}-${StayWindow.iso(checkIn)}'),
          stay: s,
          index: index,
          fit: _supply.stayFitOf(s.id),
          status: asked?.display,
          statusLine: _askedLine(asked),
          readOnly: !t.writable,
          onOpen: () => Get.toNamed(AppRoutes.stayDetail, arguments: {'id': s.id, ...detailArgs}),
          onCall: () => TripStayRow.call(context, s, detailArguments: detailArgs),
          callBusy: ListingContactActions.isBusy(ListingKind.stay, s.id),
          onAsk: () => TripStayEnquirySheet.show(context, travel: t, stay: s, checkIn: checkIn, checkOut: checkOut),
        ));
  }

  Widget? _stateView(OutingTravel t, List<StayNearbyModel> all, List<StayNearbyModel> items) {
    final w = _window;
    if (w == null || w.isEmpty) {
      return TripEmpty(key: TripStayScreen.emptyKey, asset: TravelIcon.stay, tone: KitTone.stay, title: StayAskStrings.noNightsTitle, subtitle: StayAskStrings.noNightsLine);
    }
    if (_supply.stayTabOff.value) {
      return TripEmpty(key: TripStayScreen.emptyKey, asset: TravelIcon.stay, tone: KitTone.stay, title: TripStringsV2Find.staysPaused);
    }
    if (all.isEmpty) {
      if (_supply.stayFailed.value || _supply.citiesUnavailable.value) {
        return TripEmpty(
          key: TripStayScreen.errorKey,
          asset: TravelIcon.stay,
          tone: KitTone.stay,
          error: true,
          title: TripStringsV2Find.staysFailed,
          subtitle: TripStringsV2Find.checkConnection,
          onRetry: _supply.loadStays,
          retryLabel: TripStringsV2Find.retry,
        );
      }
      return TripEmpty(key: TripStayScreen.emptyKey, asset: TravelIcon.stay, tone: KitTone.stay, title: OutingStrings.noStaysTitle, subtitle: OutingStrings.noStaysLine);
    }
    if (items.isEmpty) {
      return TripEmpty(
        asset: TravelIcon.stay,
        tone: KitTone.stay,
        title: TripStringsV2Find.noMatch,
        onRetry: _supply.clearStayFilters,
        retryLabel: TripStringsV2Find.clearFilters,
      );
    }
    return null;
  }

  Widget _box(Widget child) => SliverToBoxAdapter(child: child);

  Widget _skeletons() => SliverList.builder(itemCount: 3, itemBuilder: (_, _) => const TripStayRowSkeleton());

  Widget _list(OutingTravel t) => Obx(() {
        _enq.rows.length;
        final w = _window;
        if (_supply.stayLoading.value) return _skeletons();
        if (w == null) return _box(const SizedBox.shrink());
        final all = _supply.stays;
        final items = _supply.filteredStays;
        final state = _stateView(t, all, items);
        final asked = _askedOf(_enq.stayRowsOf(t.tripId));
        final pinned = _pinned(items, asked);
        if (state != null && pinned.isEmpty) return _box(state);
        if (_split.value) return _splitList(t, w, items);
        final rows = [...pinned, ...items];
        return SliverList.builder(
          itemCount: rows.length + 1,
          itemBuilder: (_, i) => i == rows.length ? _nightByNight(w) : _row(t, rows[i], w.checkIn, w.checkOut, asked[rows[i].id], i),
        );
      });

  Widget _nightByNight(StayWindow w) {
    if (w.nights < 2) return Gap.v(8);
    return Padding(
      padding: DS.gapInsets(t: 4, b: 6),
      child: Center(
        child: Tap3D(
          key: TripStayScreen.nightByNightKey,
          label: TripStringsV2Find.nightByNight,
          selected: _split.value,
          onTap: () => _split.value = !_split.value,
          child: Padding(
            padding: DS.sym(h: 16, v: 10),
            child: Text(TripStringsV2Find.nightByNight, style: Ink3D.text(14, FontWeight.w700, _tone.text, letterSpacing: 0)),
          ),
        ),
      ),
    );
  }

  Widget _splitList(OutingTravel t, StayWindow w, List<StayNearbyModel> items) {
    final nights = w.nightDates;
    return SliverList.builder(
      itemCount: nights.length + 1,
      itemBuilder: (_, i) {
        if (i == nights.length) {
          return Column(
            children: [
              Padding(
                padding: DS.gapInsets(t: 8, b: 8),
                child: Text(TripStringsV2Find.splitNote, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              ),
              _nightByNight(w),
            ],
          );
        }
        final night = nights[i];
        final next = DateTime(night.year, night.month, night.day + 1);
        final asked = _askedOf(_enq.stayRowsOf(t.tripId), night: night);
        final rows = [..._pinned(items, asked), ...items];
        final open = _expanded.contains(night);
        final visible = open ? rows : rows.take(_nightPreview).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: DS.gapInsets(t: 16, b: 8),
              child: Semantics(
                header: true,
                child: Text(TripStringsV2Find.nightLabel(i + 1 + TripClock.daysBetween(t.start ?? night, w.checkIn), TripFormat.shortDate(night)),
                    style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              ),
            ),
            for (final (j, s) in visible.indexed) _row(t, s, night, next, asked[s.id], j),
            if (rows.length > _nightPreview)
              Center(
                child: TextLink(
                  label: open ? TripStringsV2Find.showLess : TripStringsV2Find.showAll(rows.length),
                  onTap: () => open ? _expanded.remove(night) : _expanded.add(night),
                  tone: KitTone.stay,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget? _repliesButton(OutingTravel t) => Obx(() {
        final any = _enq.stayRowsOf(t.tripId).any((e) => e.isOpen || e.isConfirmed || e.isBooked);
        if (!any) return const SizedBox.shrink();
        return Tap3D(
          key: TripStayScreen.repliesKey,
          label: StayAskStrings.replies,
          onTap: () => TripNavigation.openReplies(t.tripId),
          child: Container(
            decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow)),
            child: Center(child: Art3D(asset: ListingArt.clipboard, size: 24, shadowAlpha: 0.2)),
          ),
        );
      });

  @override
  Widget build(BuildContext context) {
    final t = _travel;
    final f = _failure;
    return CreateFlowScaffold(
      tone: _tone,
      title: TravelStrings.findStay,
      trailing: t == null ? null : _repliesButton(t),
      question: t == null
          ? null
          : QuestionBlock(tone: _tone, art: HubArt.camping, title: StayAskStrings.staysIn(t.city.name), sub: _subtitle(t)),
      body: t == null
          ? Center(
              child: f == null
                  ? KitDots(color: _tone.g2)
                  : Padding(
                      padding: DS.all(24),
                      child: StateCard.error(
                        key: TripStayScreen.errorKey,
                        title: OutingStrings.failed,
                        message: f is OutingOffline ? TripStringsV2Find.checkConnection : null,
                        actionLabel: OutingStrings.retry,
                        onAction: () => _load(force: true),
                        layout: StateLayout.plain,
                      ),
                    ),
            )
          : RefreshIndicator(
              color: _tone.g2,
              onRefresh: () async {
                unawaited(_enq.loadTripRows(t.tripId));
                await _supply.loadStays();
              },
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: DS.gapInsets(l: 20, t: 14, r: 20, b: 16),
                    sliver: SliverMainAxisGroup(
                      slivers: [
                        SliverToBoxAdapter(
                          child: Obx(() => _supply.byPlaces.value && _supply.stays.isNotEmpty
                              ? Padding(
                                  padding: DS.gapInsets(b: 14),
                                  child: InfoNote(key: TripStayScreen.sortedKey, text: OutingStrings.sortedByPlaces, tone: _tone),
                                )
                              : const SizedBox.shrink()),
                        ),
                        _list(t),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      footer: const SizedBox.shrink(),
    );
  }
}

/// Night cover of a stay row by its own dates (Night by night asks one night per row).
abstract final class TripEnquiryRulesView {
  static bool covers(TripEnquiryModel e, DateTime night) {
    final a = e.checkIn;
    final b = e.checkOut;
    if (a == null || b == null) return false;
    final n = TripClock.dateOnly(night);
    return !n.isBefore(TripClock.dateOnly(a)) && n.isBefore(TripClock.dateOnly(b));
  }
}
