import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import '../../../config/app_insets.dart';
import '../guest/taxi_card.dart';
import 'journey_plan_controller.dart';
import 'journey_plan_screen.dart';
import 'models/taxi_ways_models.dart';
import 'taxi_ways_strings.dart';
import 'trip_strings_a6.dart';
import 'widgets/journey_driver_card.dart';
import 'widgets/journey_rail.dart';
import 'widgets/road_view.dart';

class JourneyRoadScreen extends StatefulWidget {
  const JourneyRoadScreen({super.key});

  @override
  State<JourneyRoadScreen> createState() => _JourneyRoadScreenState();
}

class _JourneyRoadScreenState extends State<JourneyRoadScreen> with TickerProviderStateMixin {
  static const double _maxWidth = 720;
  static const double _sheetMin = 0.22;
  static const double _sheetStart = 0.34;

  JourneyPlanController? _c;
  String? _tag;
  Object? _raw;
  bool _read = false;
  int? _selected;
  late final AnimationController _ac = AnimationController(duration: const Duration(milliseconds: 600), vsync: this)..forward();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_read) return;
    _read = true;
    final route = ModalRoute.of(context);
    _raw = route?.settings.arguments;
    final args = JourneyOpenArgs.of(_raw);
    if (args == null) {
      JourneyPlanScreen.logInvalid('JourneyRoadScreen', _raw);
      return;
    }
    _tag = 'journey-road-${identityHashCode(route)}';
    final c = Get.put(JourneyPlanController(args), tag: _tag);
    _c = c;
  }

  @override
  void dispose() {
    _ac.dispose();
    if (_tag != null) Get.delete<JourneyPlanController>(tag: _tag);
    super.dispose();
  }

  void _select(int legIndex) => setState(() => _selected = _selected == legIndex ? null : legIndex);

  void _close() {
    final c = _c;
    Get.back(result: c == null ? null : Map<int, WayDriver>.from(c.chosen));
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) {
      return Scaffold(
        backgroundColor: DesignColors.scaffold,
        body: Column(children: [
          TemplateEntrance(animation: templateInterval(_ac, 0, 2), animationController: _ac, offset: 0, child: JourneyPlanScreen.header(context, title: TaxiWaysStrings.onTheRoad)),
          Expanded(child: JourneyPlanScreen.invalidBody(_raw)),
        ]),
      );
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: DesignColors.scaffold,
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
          child: Obx(() {
            final plan = c.plan.value;
            return Column(children: [
            TemplateEntrance(
              animation: templateInterval(_ac, 0, 2),
              animationController: _ac,
              offset: 0,
              child: JourneyPlanScreen.header(
                context,
                title: TaxiWaysStrings.onTheRoad,
                subtitle: plan.legs.isEmpty
                    ? TaxiWaysStrings.subtitle(c.args.from.name, c.args.to.name)
                    : '${TaxiWaysStrings.subtitle(plan.from.name, plan.to.name)} · ${TaxiWaysStrings.carsCount(plan.carHires)}',
              ),
            ),
            Expanded(child: _body(context, c, plan)),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, JourneyPlanController c, WayPlan plan) {
    if (plan.legs.isEmpty) {
      if (c.loading.value) {
        return ListView(padding: EdgeInsets.zero, children: const [JourneyPillSkeleton(), JourneyCardSkeleton(), JourneyCardSkeleton()]);
      }
      return ListView(padding: EdgeInsets.zero, children: [
        JourneyEmpty3D(
          art: ListingArt.worldMap,
          title: c.offline.value ? TaxiWaysStrings.offlineTitle : TaxiWaysStrings.loadFailed,
          body: TaxiWaysStrings.offlineBody,
          onAction: c.load,
          actionLabel: TaxiWaysStrings.retry,
        ),
      ]);
    }
    return LayoutBuilder(builder: (context, box) {
      final reserve = box.maxHeight * _sheetMin + DS.s(16);
      return Stack(children: [
        Positioned.fill(
          child: ListView(
            padding: EdgeInsets.only(bottom: reserve),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: Obx(() => RoadView(
                        plan: plan,
                        chosen: Map<int, WayDriver>.from(c.chosen),
                        people: c.args.people,
                        selectedLeg: _selected,
                        onSelectLeg: _select,
                      )),
                ),
              ),
            ],
          ),
        ),
        FadeTransition(
          opacity: templateInterval(_ac, 1, 2),
          child: DraggableScrollableSheet(
            initialChildSize: _sheetStart,
            minChildSize: _sheetMin,
            maxChildSize: 0.9,
            builder: (context, scroll) => _sheet(context, c, plan, scroll),
          ),
        ),
      ]);
    });
  }

  Widget _sheet(BuildContext context, JourneyPlanController c, WayPlan plan, ScrollController scroll) {
    return Container(
      decoration: BoxDecoration(
        color: DesignColors.sheet,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(DS.radius(32)), topRight: Radius.circular(DS.radius(32))),
        boxShadow: DS.shadows(JourneyInk.sheetShadow),
      ),
      child: Obx(() {
        final chosen = c.chosen;
        final legs = plan.legs;
        return ListView(
          controller: scroll,
          padding: EdgeInsets.fromLTRB(0, DS.s(8), 0, DS.s(16) + AppInsets.bottomViewPadding(context)),
          children: [
            Center(
              child: Container(
                width: DS.s(40),
                height: DS.s(4),
                margin: EdgeInsets.only(bottom: DS.s(4)),
                decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(2)),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final (i, leg) in legs.indexed)
                    if ((chosen[leg.index] ?? leg.firstDriver) != null) ..._legCard(context, c, leg, (chosen[leg.index] ?? leg.firstDriver)!, i, legs.length),
                ]),
              ),
            ),
          ],
        );
      }),
    );
  }

  List<Widget> _legCard(BuildContext context, JourneyPlanController c, WayLeg leg, WayDriver d, int i, int count) {
    final seats = TripStringsA6.legSeats(leg);
    final line = Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.4);
    final callLabel = TaxiWaysStrings.callName(d.driverName);
    return [
      TaxiLegFrame(
        color: JourneyRail.toneFor(leg.index).g1,
        margin: DS.gapInsets(l: 18, t: 10, r: 18),
        picked: _selected == leg.index,
        onTap: () => _select(leg.index),
        semanticsLabel: '${d.driverName}, ${TaxiWaysStrings.subtitle(leg.from.name, leg.to.name)}',
        child: Row(
          children: [
            TaxiArtTile(url: d.displayPhotoUrl, art: JourneyArt.forVehicle(d.vehicleTypeName, d.seats)),
            Gap.h(12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (count > 1) Text(TaxiWaysStrings.carOf(i + 1, count).toUpperCase(), style: Ink3D.text(11, FontWeight.w700, Ink3D.grey, letterSpacing: 0.4)),
                  Text(d.driverName, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                  Text(JourneyDriverCard.vehicleLine(d), style: line),
                  Text([JourneyDriverCard.fareText(d), TaxiWaysStrings.toPlace(leg.to.name)].where((e) => e.isNotEmpty).join(' · '), style: line),
                  if (seats != null) Text(seats, style: line),
                ],
              ),
            ),
            Gap.h(8),
            Tooltip(
              message: callLabel,
              excludeFromSemantics: true,
              child: Tap3D(
                onTap: () => JourneyDriverCard.call(d),
                label: callLabel,
                exclude: true,
                child: Container(
                  width: DS.s(44),
                  height: DS.s(44),
                  decoration: BoxDecoration(color: ListingPalette.indigo.button, shape: BoxShape.circle),
                  child: Icon(Icons.call_rounded, size: DS.s(20), color: ListingPalette.indigo.text),
                ),
              ),
            ),
          ],
        ),
      ),
      if (leg.otherCount > 0)
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: DS.insets(t: 6, r: 18),
            child: JourneyChip3D(label: '${TaxiWaysStrings.otherDrivers(leg.otherCount)} ›', onTap: () => c.changeDriver(context, leg)),
          ),
        ),
    ];
  }
}
