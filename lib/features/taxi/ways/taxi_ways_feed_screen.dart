import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import 'package:bakhli/design/extra/trip_plan_look.dart';
import 'package:bakhli/design/extra/ways_kit.dart';
import '../../../models/place_result_model.dart';
import '../../../widgets/listing_contact_actions.dart';
import '../../trip/trip_strings_final_aa.dart';
import 'change_driver_sheet.dart';
import 'destination_section.dart';
import 'widgets/journey_driver_card.dart';
import 'models/taxi_ways_models.dart';
import 'taxi_ways_controller.dart';
import 'taxi_ways_navigation.dart';
import 'taxi_ways_strings.dart';
import 'trip_strings_a6.dart';
import 'trip_strings_mcb_a2.dart';
import 'widgets/way_driver_row.dart';
import 'widgets/way_plan_ribbon_card.dart';
import 'widgets/ways_sort_chips.dart';

class TaxiWaysFeedScreen extends StatefulWidget {
  const TaxiWaysFeedScreen({super.key, this.debugController});

  @visibleForTesting
  final TaxiWaysController? debugController;

  static String planOnlyText(int cars) => cars >= 3 ? TaxiWaysStrings.noDirect3 : TaxiWaysStrings.noDirect2;

  @override
  State<TaxiWaysFeedScreen> createState() => _TaxiWaysFeedScreenState();
}

class _TaxiWaysFeedScreenState extends State<TaxiWaysFeedScreen>
    with TickerProviderStateMixin {
  static const double _maxWidth = 720;
  static const Color _page = DesignColors.scaffold;

  final _scroll = ScrollController();
  final _scrolled = ValueNotifier<bool>(false);
  TaxiWaysController? _c;
  String? _tag;
  bool _read = false;
  int _n = 0;
  late final AnimationController _ac;

  @override
  void initState() {
    super.initState();
    _ac = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    )..forward();
    _scroll.addListener(
      () => _scrolled.value = _scroll.hasClients && _scroll.offset > 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_read) return;
    _read = true;
    if (widget.debugController != null) {
      _c = widget.debugController;
      return;
    }
    final route = ModalRoute.of(context);
    final args = route?.settings.arguments;
    if (args is Map &&
        args['from'] is PlaceResult &&
        args['to'] is PlaceResult) {
      final date = args['date'];
      final people = args['people'];
      final tripId = args['tripId'];
      final tripRole = args['tripRole'];
      final tripLegIndex = args['tripLegIndex'];
      _tag = 'ways-${identityHashCode(route)}';
      final c = Get.put(
        TaxiWaysController(
          from: args['from'] as PlaceResult,
          to: args['to'] as PlaceResult,
          fromMyLocation: args['fromMyLocation'] == true,
          date: date is DateTime ? date : null,
          people: people is int ? people : null,
          tripId: tripId is String ? tripId : null,
          tripRole: tripRole is String ? tripRole : null,
          tripLegIndex: tripLegIndex is int && tripLegIndex >= 2
              ? tripLegIndex
              : null,
          fromTrip: args['fromTrip'] == true || tripId is String,
        ),
        tag: _tag,
      );
      _c = c;
    }
  }

  @override
  void dispose() {
    _ac.dispose();
    _scroll.dispose();
    _scrolled.dispose();
    if (_tag != null) Get.delete<TaxiWaysController>(tag: _tag);
    super.dispose();
  }

  Widget _centred(Widget child) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: child,
    ),
  );

  Widget _enter(Widget child) {
    final i = _n < 7 ? _n : 7;
    _n++;
    return TemplateEntrance(
      animation: templateInterval(_ac, i, 8),
      animationController: _ac,
      child: child,
    );
  }

  Widget _back() => Tap3D(
        key: FlowHeader.backKey,
        onTap: () => Get.back(),
        label: MaterialLocalizations.of(context).backButtonTooltip,
        exclude: true,
        child: Container(
          width: HeaderButton3D.size,
          height: HeaderButton3D.size,
          decoration: const BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle),
          child: Icon(Icons.chevron_left_rounded, size: HeaderButton3D.art, color: DesignColors.brandNavy),
        ),
      );

  Widget _hero(BuildContext context, {List<Widget> children = const []}) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Container(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + DS.s(8), bottom: DS.s(14)),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [DesignColors.brandRoyal, DesignColors.brandNavy]),
            borderRadius: DS.br(const BorderRadius.vertical(bottom: Radius.circular(28))),
          ),
          child: _centred(
            Padding(
              padding: DS.sym(h: 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _back(),
                      Gap.h(12),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(TaxiWaysStrings.title, maxLines: 1, style: Ink3D.text(24, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) {
      return Scaffold(
        backgroundColor: _page,
        body: Column(
          children: [
            WaysTopBar(animation: WaysKit.topBar(_ac), child: _hero(context)),
            Expanded(
              child: ListView(
                children: [
                  JourneyEmpty3D(
                    tone: ListingTone.indigo,
                    art: ListingArt.compass,
                    title: TaxiWaysStrings.noWays,
                    body: TripStringsA6.waysGoneBody,
                    actionLabel: TripStringsA6.goBack,
                    onAction: () => Get.back(),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: _page,
      body: Stack(
        children: [
          RefreshIndicator(
            color: ListingPalette.indigo.text,
            onRefresh: c.pullRefresh,
            child: CustomScrollView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: WaysTopBar(
                    animation: WaysKit.topBar(_ac),
                    child: _header(context, c),
                  ),
                ),
                SliverToBoxAdapter(
                  child: _centred(Obx(() => _body(context, c))),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(DS.s(24), DS.gv(8), DS.s(24), DS.gv(24)),
                    child: Obx(
                      () => c.result.value != null
                          ? const SizedBox.shrink()
                          : Text(
                              TaxiWaysStrings.faresNote,
                              textAlign: TextAlign.center,
                              style: FitnessAppTheme.caption.copyWith(fontSize: DS.f(12)),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(top: 0, left: 0, right: 0, child: _statusCover(context)),
        ],
      ),
    );
  }

  Widget _statusCover(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _scrolled,
    builder: (_, scrolled, _) => IgnorePointer(
      child: Container(
        height: scrolled ? MediaQuery.paddingOf(context).top : 0,
        color: DesignColors.brandNavy,
      ),
    ),
  );

  Widget _header(BuildContext context, TaxiWaysController c) {
    return Obx(
      () => _hero(
        context,
        children: [
          Gap.v(12),
          _routeCard(c),
          Gap.v(10),
          Wrap(
            spacing: DS.gh(8),
            runSpacing: DS.gv(8),
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [_dateChip(context, c), _peopleStepper(c)],
          ),
          if (c.lockedDate)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(6), left: DS.s(4)),
              child: Text(
                TripStringsMcbA2.travelDayOfTrip,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ink3D.text(11, FontWeight.w400, DesignColors.onPrimary, letterSpacing: 0),
              ),
            ),
        ],
      ),
    );
  }

  Widget _pill({required Widget child, VoidCallback? onTap}) => DecoratedBox(
    decoration: BoxDecoration(
      color: DesignColors.surface,
      borderRadius: DS.br(WaysKit.pillRadius),
      boxShadow: DS.shadows(Ink3D.softShadow),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: DS.br(WaysKit.pillRadius),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(44)),
          child: child,
        ),
      ),
    ),
  );

  TextStyle get _pillText => Ink3D.text(13, FontWeight.w600, Ink3D.body, letterSpacing: 0);

  Widget _dateChip(BuildContext context, TaxiWaysController c) {
    final locked = c.lockedDate;
    final chip = _pill(
      onTap: locked ? null : () => _pickDate(context, c),
      child: Padding(
        padding: DS.sym(h: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            locked
                ? Icon(
                    Icons.lock_rounded,
                    size: DS.s(14),
                    color: ListingTone.indigo.text,
                  )
                : const TravelIcon(TravelIcon.calendar, size: 18),
            SizedBox(width: DS.s(6)),
            Flexible(
              child: Text(
                _dateText(c.date.value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _pillText,
              ),
            ),
          ],
        ),
      ),
    );
    if (!locked) return chip;
    return Tooltip(message: TripStringsMcbA2.travelDayOfTrip, child: chip);
  }

  static String _dateText(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = DateTime(d.year, d.month, d.day).difference(today).inDays;
    if (diff == 0)
      return '${TaxiWaysStrings.today} · ${TaxiWaysStrings.dateChip(d)}';
    if (diff == 1)
      return '${TaxiWaysStrings.tomorrow} · ${TaxiWaysStrings.dateChip(d)}';
    return TaxiWaysStrings.dateChip(d);
  }

  Future<void> _pickDate(BuildContext context, TaxiWaysController c) async {
    final picked = await TemplateCalendarPopup.pickDate(
      context,
      initial: c.date.value,
      first: TaxiWaysController.firstDate(),
      last: TaxiWaysController.lastDate(),
      tone: KitTone.brand,
    );
    if (picked != null) c.setDate(picked);
  }

  static const String _peopleIcon =
      ListingArt.panda;

  Widget _peopleStepper(TaxiWaysController c) {
    final n = c.people.value;
    if (c.lockedPeople) {
      return _pill(
        child: Padding(
          padding: DS.sym(h: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TravelIcon(_peopleIcon, size: 18),
              SizedBox(width: DS.s(6)),
              Text(TaxiWaysStrings.people(n), style: _pillText),
            ],
          ),
        ),
      );
    }
    Widget btn(IconData icon, bool enabled, VoidCallback onTap) => SizedBox(
      width: DS.s(44),
      height: DS.s(44),
      child: InkResponse(
        onTap: enabled ? onTap : null,
        child: Icon(
          icon,
          size: DS.s(18),
          color: enabled
              ? ListingTone.indigo.text
              : Ink3D.hint,
        ),
      ),
    );
    return _pill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(Icons.remove_rounded, n > 1, () => c.setPeople(n - 1)),
          const TravelIcon(_peopleIcon, size: 18),
          SizedBox(width: DS.s(6)),
          Text(TaxiWaysStrings.people(n), style: _pillText),
          btn(
            Icons.add_rounded,
            n < TaxiWaysController.maxPeople,
            () => c.setPeople(n + 1),
          ),
        ],
      ),
    );
  }

  Widget _routeCard(TaxiWaysController c) {
    final r = c.result.value;
    final fromName = c.from.value.name.isNotEmpty
        ? c.from.value.name
        : (r?.from.name ?? '');
    final toName = r != null && r.to.name.isNotEmpty
        ? r.to.name
        : c.to.value.name;
    final locked = c.lockedEnds;
    Widget end(String label, String name) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FitnessAppTheme.caption.copyWith(
                  fontSize: DS.f(11),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: DesignColors.textSecondary,
                ),
              ),
            ),
            if (locked) ...[
              SizedBox(width: DS.s(4)),
              Icon(
                Icons.lock_rounded,
                size: DS.s(11),
                color: DesignColors.textSecondary,
              ),
            ],
          ],
        ),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: FitnessAppTheme.title.copyWith(fontSize: DS.f(16), color: DesignColors.textStrong),
        ),
      ],
    );
    Widget dot(bool filled) => Container(
      width: DS.s(12),
      height: DS.s(12),
      margin: EdgeInsets.only(right: DS.s(12)),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? DesignColors.brandRoyal : DesignColors.surface,
        border: Border.all(color: DesignColors.brandRoyal, width: DS.s(3)),
      ),
    );
    final fromLabel = c.fromMyLocation.value
        ? TaxiWaysStrings.fromMyLocationLabel
        : TaxiWaysStrings.fromLabel;
    final day = c.segmentDay;
    return Container(
      padding: DS.sym(h: 14, v: 10),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.br(CardRadius.card),
        boxShadow: DS.shadows(PickKit.greyShadow()),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [dot(false), Expanded(child: end(fromLabel, fromName))]),
          Container(height: DS.s(1), margin: DS.insets(l: 24, t: 6, b: 6), color: ListingPalette.indigo.line),
          Row(children: [dot(true), Expanded(child: end(TaxiWaysStrings.toLabel, toName))]),
          if (locked && day != null) ...[
            Gap.v(8),
            Container(
              padding: DS.sym(h: 10, v: 6),
              decoration: BoxDecoration(
                color: TripLook.surface,
                borderRadius: DS.circular(10),
              ),
              child: Row(
                children: [
                  const TravelIcon(TravelIcon.route, size: 16),
                  SizedBox(width: DS.s(6)),
                  Expanded(
                    child: Text(
                      TripStringsMcbA2.fromYourTrip(day),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FitnessAppTheme.caption.copyWith(
                        fontSize: DS.f(11.5),
                        fontWeight: FontWeight.w600,
                        color: ListingPalette.indigo.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _body(BuildContext context, TaxiWaysController c) {
    _n = 0;
    final r = c.result.value;
    if (r == null) {
      if (c.isLoading.value) return _skeleton();
      final empty = JourneyEmpty3D(
        tone: ListingTone.indigo,
        artSize: MediaQuery.sizeOf(context).height < 700 ? 56 : null,
        compact: MediaQuery.sizeOf(context).height < 700,
        art: c.isOffline.value ? ListingArt.worldMap : ListingArt.taxi,
        title: c.isOffline.value
            ? TaxiWaysStrings.offlineTitle
            : (c.tabOff.value
                  ? TaxiWaysStrings.taxisOff
                  : TaxiWaysStrings.loadFailed),
        body: c.isOffline.value || c.errorText.value.isEmpty
            ? TaxiWaysStrings.offlineBody
            : c.errorText.value,
        actionLabel: c.tabOff.value ? null : TaxiWaysStrings.retry,
        onAction: c.tabOff.value ? null : c.retry,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [empty, _foot(TaxiWaysStrings.faresNote, center: true)],
      );
    }
    final rows = _ordered(c.rows);
    final sort = c.sort.value;
    final children = <Widget>[];
    if (c.isLoading.value) {
      children.add(
        LinearProgressIndicator(
          minHeight: 2,
          color: ListingPalette.indigo.text,
          backgroundColor: Colors.transparent,
        ),
      );
    }
    if (c.isOffline.value) children.add(_offlineBanner());
    if (r.allTheWay.isEmpty && r.plans.isNotEmpty) {
      children.add(
        _enter(
          DisclaimerBanner(
            art: ListingArt.taxi,
            margin: _bannerMargin,
            text: r.plans.first.legs.length >= 3 ? TaxiWaysStrings.noDirect3 : TaxiWaysStrings.noDirect2,
          ),
        ),
      );
    }
    if (rows.length > 1) {
      children.add(
        _enter(
          Padding(
            padding: EdgeInsets.fromLTRB(DS.s(_side), DS.gv(12), DS.s(_side), 0),
            child: WaysSortChips(value: sort, onChanged: c.setSort),
          ),
        ),
      );
    }
    if (!r.hasWays && (c.forSegment || c.forTrip)) {
      children.add(
        _enter(
          Padding(
            padding: EdgeInsets.zero,
            child: _gapCard(context, c, r),
          ),
        ),
      );
    } else if (!r.hasWays) {
      children.add(
        _enter(
          JourneyEmpty3D(
            tone: ListingTone.indigo,
            art: ListingArt.compass,
            compact: true,
            title: TaxiWaysStrings.noWays,
            body: TaxiWaysStrings.noWaysBody(
              r.to.name.isNotEmpty ? r.to.name : c.to.value.name,
            ),
          ),
        ),
      );
    } else {
      children.addAll(_rows(context, c, r, rows, sort));
    }
    if (r.hasWays) children.add(_enter(_foot('${TaxiWaysStrings.faresNote} ${TaxiWaysStrings.payLine}', center: true)));
    if (!c.inTrip) {
      children.add(Gap.v(8));
      children.add(
        AtDestinationSection(
          cityName: r.to.name.isNotEmpty ? r.to.name : c.to.value.name,
          date: c.date.value,
          localTaxis: r.localTaxis,
          stays: r.stays,
          reachFirstPlace: r.reachFirstPlace,
          hasWays: r.hasWays,
          citiesUnavailable: r.citiesUnavailable,
        ),
      );
    }
    if (!r.hasWays) children.add(_foot('${TaxiWaysStrings.faresNote} ${TaxiWaysStrings.payLine}'));
    children.add(
      SizedBox(height: DS.gv(32) + MediaQuery.viewPaddingOf(context).bottom),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _foot(String text, {bool center = false}) => Padding(
    padding: EdgeInsets.fromLTRB(DS.s(22), DS.gv(22), DS.s(22), 0),
    child: Row(
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(child: Text(text, textAlign: center ? TextAlign.center : TextAlign.start, style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, height: 1.45))),
      ],
    ),
  );

  static const double _side = 16;
  static EdgeInsets get _bannerMargin => EdgeInsets.fromLTRB(DS.s(18), DS.gv(12), DS.s(18), 0);

  Widget _gapCard(
    BuildContext context,
    TaxiWaysController c,
    TaxiWaysResult r,
  ) {
    final from = c.from.value.name.isNotEmpty ? c.from.value.name : r.from.name;
    final to = r.to.name.isNotEmpty ? r.to.name : c.to.value.name;
    return JourneyGapCard3D(
      title: TripStringsMcbA2.noDriverGoes(from, to),
      tag: TripStringsMcbA2.nobodyListed,
      body: TripStringsMcbA2.reachHubThen(c.gapHub, to),
      actionLabel: TripStringsMcbA2.searchAgain,
      onAction: c.isLoading.value ? null : c.retry,
    );
  }

  Widget _skeleton() => Padding(
    key: const ValueKey('list-loading'),
    padding: EdgeInsets.only(top: DS.gv(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WideCardSkeleton(),
        const WideCardSkeleton(),
        const WideCardSkeleton(),
      ],
    ),
  );

  Widget _offlineBanner() => Padding(
    padding: EdgeInsets.fromLTRB(DS.s(_side), DS.gv(12), DS.s(_side), 0),
    child: JourneyBanner3D(
      text: '${TaxiWaysStrings.offlineTitle} · ${TaxiWaysStrings.offlineBody}',
    ),
  );

  String? _bestReason(TaxiWaysResult r, Object row) {
    final b = r.bestWay;
    if (b == null) return null;
    if (row is WayDriver && b.isDriver && b.id == row.taxiId) {
      return row.basedHere
          ? TaxiWaysStrings.bestBasedHereReason
          : TaxiWaysStrings.bestDriverReason;
    }
    if (row is WayPlan && b.isPlan && b.id == row.planKey) {
      if (row.isDirectCover)
        return TripStringsFinalAa.coverReason(row.carHires, row.total);
      return TaxiWaysStrings.bestPlanReason(row.legs.length - 1, row.total);
    }
    return null;
  }

  List<Widget> _rows(
    BuildContext context,
    TaxiWaysController c,
    TaxiWaysResult r,
    List<Object> rows,
    WaysSort sort,
  ) {
    final out = <Widget>[];
    var lastCars = 0;
    var bestShown = false;
    final people = c.people.value;
    final hasOnTheWay = rows.any((e) => e is WayDriver && e.isOnTheWay);
    var onTheWayShown = false;
    if (hasOnTheWay && rows.first is WayDriver) {
      out.add(_enter(TitleRow3D(title: TaxiWaysStrings.directHeader, tone: ListingTone.indigo)));
    }
    for (final row in rows) {
      if (row is WayDriver && row.isOnTheWay && !onTheWayShown) {
        onTheWayShown = true;
        lastCars = 0;
        out.add(_enter(TitleRow3D(title: TaxiWaysStrings.onTheWayHeader, subtitle: TaxiWaysStrings.onTheWayBody, tone: ListingTone.indigo)));
      }
      final cars = rowCars(row, people);
      if (sort == WaysSort.fewestCars && lastCars != 0 && cars != lastCars) {
        out.add(_enter(_groupHeader(r, cars, people)));
      }
      lastCars = cars;
      String? reason;
      if (!bestShown) {
        reason = _bestReason(r, row);
        if (reason != null) bestShown = true;
      }
      if (row is WayDriver) {
        WayDriverRow build() => WayDriverRow(
          key: ValueKey('d-${row.taxiId}'),
          driver: row,
          people: people,
          bestReason: reason,
          onTap: () => _openDriver(c, r, row),
          onCall: row.hasContact
              ? () => JourneyDriverCard.call(row)
              : () => ListingContactActions.call(context, kind: ListingKind.taxi, id: row.taxiId),
          onWhatsApp: row.whatsApp != null ? () => JourneyDriverCard.whatsApp(row) : null,
          callBusy: ListingContactActions.isBusy(ListingKind.taxi, row.taxiId),
        );
        out.add(_enter(Obx(build)));
      } else if (row is WayPlan) {
        out.add(
          _enter(
            Obx(
              () => WayPlanRibbonCard(
                key: ValueKey('p-${row.planKey}'),
                plan: row,
                planIndex: r.plans.indexOf(row),
                bestReason: reason,
                chosen: Map<int, WayDriver>.from(c.chosenOf(row.planKey)),
                people: people,
                onChangeDriver: (leg) => _changeDriver(context, c, row, leg),
                onOpen: () => TaxiWaysNavigation.openPlan(c.openArgs(row)),
              ),
            ),
          ),
        );
      }
    }
    return out;
  }

  Future<void> _changeDriver(BuildContext context, TaxiWaysController c, WayPlan plan, WayLeg leg) async {
    final picked = await ChangeDriverSheet.show(
      context,
      leg: leg,
      people: c.people.value,
      current: c.chosenFor(plan.planKey, leg.index) ?? leg.driverFor(null),
    );
    if (picked != null) c.choose(plan.planKey, leg.index, picked);
  }

  Widget _groupHeader(TaxiWaysResult r, int cars, int people) {
    String? sub;
    if (cars == 2 && r.allTheWay.isNotEmpty) {
      final twoCar = r.plans
          .where((p) => p.legs.length == 2 && p.carHires == 2)
          .toList();
      final cheapestDriver = r.allTheWay
          .map((d) => d.groupFare(people))
          .reduce((a, b) => a < b ? a : b);
      if (twoCar.isNotEmpty &&
          twoCar.map((p) => p.total).reduce((a, b) => a < b ? a : b) <
              cheapestDriver) {
        final names = <String>[];
        for (final p in twoCar) {
          final n = p.legs.first.to.name;
          if (n.isNotEmpty && !names.contains(n)) names.add(n);
          if (names.length == 2) break;
        }
        if (names.isNotEmpty)
          sub = TaxiWaysStrings.cheaperOneChange(
            TaxiWaysStrings.orPlaces(names),
          );
      }
    }
    return TitleRow3D(title: TaxiWaysStrings.orInCars(cars), subtitle: sub, tone: ListingTone.indigo);
  }

  List<WayDriver> _companions(TaxiWaysResult r, WayDriver first) {
    final rest = _basedHereFirst(
      r.allTheWay.where((d) => d.taxiId != first.taxiId),
    );
    return [first, ...rest.take(2)];
  }

  static List<WayDriver> _basedHereFirst(Iterable<WayDriver> list) => [
    ...list.where((d) => d.basedHere),
    ...list.where((d) => !d.basedHere),
  ];

  void _openDriver(TaxiWaysController c, TaxiWaysResult r, WayDriver d) {
    final plan = c.singlePlan(_companions(r, d));
    TaxiWaysNavigation.openPlan(c.openArgs(plan, synthetic: true));
  }

  List<Object> _ordered(List<Object> rows) => onTheWayLast(rows);

}
