import 'dart:async';
import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_trip_replies.dart';
import 'package:get/get.dart';
import '../../../utils/contact_launcher.dart';
import '../../outings/dates/outing_travel.dart';
import '../../outings/dates/travel_strings.dart';
import '../controllers/trip_enquiry_controller.dart';
import '../controllers/trip_supply_controller.dart';
import '../enquiries/similar_stays.dart';
import '../enquiries/traveller_enquiry_card.dart';
import '../models/trip_enquiry_model.dart';
import '../trip_navigation.dart';
import '../trip_strings.dart';
import '../trip_strings_a5.dart';
import '../utils/trip_clock.dart';
import '../utils/trip_format.dart';
import '../widgets/trip_not_found_view.dart';
import '../widgets/trip_status.dart';
import 'trip_replies_leg_parts.dart';

/// Stay replies of one outing (one city, rows by dates). Args `{tripId, enquiryId?}`.
class TripRepliesScreen extends StatefulWidget {
  const TripRepliesScreen({super.key});

  @override
  State<TripRepliesScreen> createState() => _TripRepliesScreenState();
}

const int _maxOpenAsks = 3;

class _TripRepliesScreenState extends State<TripRepliesScreen> with TickerProviderStateMixin {
  late final AnimationController _anim;
  String _shown = '';
  final TripEnquiryController _enq = TripEnquiryController.to;
  String? _tripId;
  String? _enquiryId;
  String? _flashId;
  Timer? _flashTimer;
  OutingTravel? _travel;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(duration: const Duration(milliseconds: 600), vsync: this);
    final args = Get.arguments;
    final map = args is Map ? args : const {};
    final id = map['tripId']?.toString();
    _tripId = id == null || id.isEmpty ? null : id;
    _enquiryId = map['enquiryId']?.toString();
    _flashId = _enquiryId;
    _flashTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _flashId = null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  void _play(String kind) {
    if (_shown == kind) return;
    _shown = kind;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _anim.forward(from: 0);
    });
  }

  Future<void> _load() async {
    final id = _tripId;
    if (id == null) {
      setState(() => _gone = true);
      return;
    }
    final focus = _enquiryId;
    final travel = OutingTravel.load(id);
    await Future.wait([_enq.loadTripRows(id), if (focus != null) _enq.refreshOne(focus)]);
    final t = await travel;
    if (!mounted) return;
    setState(() {
      _travel = t.valueOrNull;
      _gone = t.valueOrNull == null && t.failureOrNull?.status == 404;
    });
  }

  Future<void> _refresh() async {
    final id = _tripId;
    if (id != null) await _enq.loadTripRows(id);
  }

  static int _rank(TripDisplayStatus s) => switch (s) {
        TripDisplayStatus.confirmedByBoth => 0,
        TripDisplayStatus.confirmedByYou => 1,
        TripDisplayStatus.offered => 2,
        TripDisplayStatus.asked => 3,
        TripDisplayStatus.shortlisted => 4,
        _ when s.isRed => 5,
        _ => 6,
      };

  List<TripEnquiryModel> _entries() {
    final id = _tripId;
    if (id == null) return const [];
    final byStay = <String, TripEnquiryModel>{};
    final focus = _enquiryId;
    final rows = _enq.stayRowsOf(id);
    for (final e in rows) {
      if (e.id == focus) byStay[e.listingId] = e;
    }
    for (final e in rows) {
      byStay.putIfAbsent(e.listingId, () => e);
    }
    final indexed = byStay.values.toList().asMap().entries.toList()
      ..sort((a, b) {
        final r = _rank(a.value.display).compareTo(_rank(b.value.display));
        return r != 0 ? r : a.key.compareTo(b.key);
      });
    return [for (final x in indexed) x.value];
  }

  String? _phone(TripEnquiryModel e) {
    final raw = e.owner.phone;
    if (raw != null && ContactLauncher.tenDigits(raw).isNotEmpty) return raw;
    for (final s in TripSupplyController.to.stays) {
      final p = s.ownerPhone;
      if (s.id == e.listingId && p != null && ContactLauncher.tenDigits(p).isNotEmpty) return p;
    }
    return null;
  }

  int? _listed(TripEnquiryModel e) {
    final dated = e.status == TripEnquiryStatuses.asked ? e.listedPerNight : null;
    if (dated != null) return dated;
    for (final s in TripSupplyController.to.stays) {
      if (s.id == e.listingId) return s.minPricePerNight;
    }
    return null;
  }

  String _subtitle() {
    final t = _travel;
    if (t == null) return '';
    final a = t.start, b = t.end;
    return [t.city.name, if (a != null && b != null) TripFormat.dayMonthRange(a, b), TravelStrings.people(t.adults, t.children)]
        .where((x) => x.isNotEmpty)
        .join(' · ');
  }

  bool get _ended {
    final end = _travel?.end;
    return end != null && TripClock.dateOnly(end).isBefore(TripClock.today());
  }

  bool get _editable => (_travel?.writable ?? false) && !_ended;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: DesignColors.scaffold,
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PlainHeader(
                title: TripStrings.stayReplies,
                subtitle: _subtitle(),
                onBack: () => Get.back(),
                trailing: const ExcludeSemantics(child: Art3D(asset: ListingArt.hotel, size: 52)),
              ),
              Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: _buildBody())),
            ],
          ),
        ),
      );

  Widget _scroll(List<Widget> children, [String kind = 'list']) {
    _play(kind);
    return RefreshIndicator(
      color: _tone.g2,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: DS.s(24) + MediaQuery.paddingOf(context).bottom),
        children: [
          for (var i = 0; i < children.length; i++)
            TemplateEntrance(
              animation: templateInterval(_anim, i, children.length),
              animationController: _anim,
              child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: children[i])),
            ),
        ],
      ),
    );
  }

  Widget _buildBody() => Obx(() {
        _enq.rows.length;
        _enq.busyIds.length;
        final id = _tripId;
        if (_gone || id == null) return const TripNotFoundView();
        final entries = _entries();
        final loading = _enq.loadingTrips.contains(id);
        if (entries.isEmpty && (loading || _travel == null && !_enq.failedTrips.contains(id))) {
          _play('loading');
          return ListView(
            physics: const NeverScrollableScrollPhysics(),
            children: const [ReplyCardSkeleton(), ReplyCardSkeleton(), ReplyCardSkeleton()],
          );
        }
        if (entries.isEmpty && _enq.failedTrips.contains(id)) return _scroll([_error(_refresh)], 'failed');
        if (entries.isEmpty) {
          return _scroll([
            RepliesEmpty(tone: _tone, art: ListingArt.roundPushpin, title: TripStrings.noRepliesYet, message: TripStrings.hostsReply),
          ], 'empty');
        }
        final nothingToAsk = _editable && entries.every((e) => e.isRed);
        final list = _scroll([
          if (nothingToAsk)
            RepliesBanner(bad: true, art: ListingArt.roundPushpin, text: TripStrings.allAsksEnded, actionLabel: TripStrings.findAnother, onAction: _findAnother),
          for (var i = 0; i < entries.length; i++) _card(entries[i]),
          if (_similarRef(entries) case final ref?) SimilarStaysCard(reference: ref, onFindAnother: _findAnother),
        ], 'list');
        if (!_canAskAnother(entries)) return list;
        return Column(
          children: [
            Expanded(child: list),
            PinnedBar(children: [ArtPillButton(tone: _tone, art: ListingArt.hotel, label: TripStringsA5.askAnotherStay, onTap: _findAnother, margin: EdgeInsets.zero)]),
          ],
        );
      });

  static final ListingTone _tone = ListingTone.indigo;

  void _findAnother() {
    final id = _tripId;
    if (id != null) TripNavigation.openStay(id);
  }

  Widget _error(Future<void> Function() onRetry) => RepliesEmpty(
        tone: _tone,
        art: ListingArt.worldMap,
        title: TripStrings.couldNotLoad,
        message: TripStrings.checkConnection,
        actionLabel: TripStrings.retry,
        onAction: () => onRetry(),
      );

  bool _canAskAnother(List<TripEnquiryModel> entries) {
    if (!_editable || entries.any((e) => e.isBooked)) return false;
    return entries.where((e) => e.display.isOpen && !e.isQuiet).length < _maxOpenAsks;
  }

  TripEnquiryModel? _similarRef(List<TripEnquiryModel> entries) {
    if (!_editable || entries.any((e) => e.isBooked)) return null;
    TripEnquiryModel? best;
    for (final e in entries) {
      if (!SimilarStaysSheet.canShow(e)) continue;
      final ended = e.isQuiet || e.isRed || (!e.isOpen && !e.isBooked);
      if (!ended) continue;
      final at = e.updatedAt ?? e.createdAt;
      final bestAt = best?.updatedAt ?? best?.createdAt;
      if (best == null || (at != null && (bestAt == null || at.isAfter(bestAt)))) best = e;
    }
    return best;
  }

  String? _range() {
    final t = _travel;
    final a = t?.start, b = t?.end;
    return a == null || b == null ? null : TripFormat.dayMonthRange(a, b);
  }

  Widget _card(TripEnquiryModel e) {
    final t = _travel;
    final notes = <(ReplyNote, String)>[
      if (t != null)
        if (TripRepliesLegParts.oldDatesNote(t, e) case final o?) (o, ListingArt.calendar),
    ];
    return TravellerEnquiryCard(
      key: ValueKey('reply-${e.listingId}-${e.id}'),
      enquiry: e,
      phone: _phone(e),
      listedPerNight: _listed(e),
      busy: _enq.busyIds.contains(e.id),
      readOnly: !(t?.writable ?? false),
      highlighted: _flashId != null && _flashId == e.id,
      planNotes: notes,
      tripRange: _range(),
      onRefresh: _refresh,
      onSimilar: _editable && SimilarStaysSheet.canShow(e) ? () => SimilarStaysSheet.show(context, reference: e) : null,
      onFindAnother: (t?.writable ?? false) ? _findAnother : null,
    );
  }
}
