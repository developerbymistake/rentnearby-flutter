import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import '../../../models/browse_item.dart';
import 'change_driver_controller.dart';
import 'models/taxi_ways_models.dart';
import 'taxi_ways_strings.dart';

class ChangeDriverSheet {
  /// Returns the picked driver, or null when dismissed or the current driver was tapped.
  static Future<WayDriver?> show(
    BuildContext context, {
    required WayLeg leg,
    required int people,
    required WayDriver? current,
  }) =>
      SheetFrame.show<WayDriver>(context, builder: (_) => _ChangeDriverBody(leg: leg, people: people, current: current));
}

class _ChangeDriverBody extends StatefulWidget {
  final WayLeg leg;
  final int people;
  final WayDriver? current;

  const _ChangeDriverBody({required this.leg, required this.people, required this.current});

  @override
  State<_ChangeDriverBody> createState() => _ChangeDriverBodyState();
}

class _ChangeDriverBodyState extends State<_ChangeDriverBody> with TickerProviderStateMixin {
  late final String _tag = 'change-driver-${widget.leg.legKey}-${identityHashCode(this)}';
  late final ChangeDriverController _ctrl;
  late final AnimationController _ac = AnimationController(duration: const Duration(milliseconds: 600), vsync: this)..forward();

  @override
  void initState() {
    super.initState();
    _ctrl = Get.put(ChangeDriverController(leg: widget.leg, people: widget.people), tag: _tag);
  }

  Widget _enter(int i, Widget child) => TemplateEntrance(
        animation: templateInterval(_ac, i < 7 ? i : 7, 8),
        animationController: _ac,
        child: child,
      );

  @override
  void dispose() {
    _ac.dispose();
    Get.delete<ChangeDriverController>(tag: _tag);
    super.dispose();
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  void _pick(WayDriver d) {
    final isCurrent = widget.current?.taxiId == d.taxiId;
    Navigator.of(context).pop(isCurrent ? null : d);
  }

  @override
  Widget build(BuildContext context) {
    final leg = widget.leg;
    return Obx(() {
      final count = _ctrl.total.value > 0 ? _ctrl.total.value : leg.driverCount;
      return Sheet3D(
        tone: ListingTone.indigo,
        centerTitle: false,
        largeTitle: true,
        size: SheetSize.list,
        title: TaxiWaysStrings.changeDriver,
        subtitle: TaxiWaysStrings.driversOn(leg.from.name, leg.to.name, count),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _enter(
              0,
              PlainChipLine(
                padding: EdgeInsets.zero,
                children: [
                  _filter(TaxiWaysStrings.seats6, _ctrl.seats6.value, _ctrl.toggleSeats6),
                  _filter(TaxiWaysStrings.suv, _ctrl.suv.value, _ctrl.toggleSuv),
                  _filter(_cap(TaxiWaysStrings.repliesInApp), _ctrl.repliesOnly.value, _ctrl.toggleReplies),
                  _filter(TaxiWaysStrings.lowestPrice, _ctrl.sort.value == ChangeDriverSort.lowestPrice, _ctrl.toggleLowestPrice),
                ],
              ),
            ),
            ..._content(),
          ],
        ),
      );
    });
  }

  Widget _filter(String label, bool selected, VoidCallback onTap) =>
      ChoicePill(tone: ListingTone.indigo, label: label, selected: selected, onTap: onTap, height: 44);

  List<Widget> _content() {
    if (_ctrl.isLoading.value) {
      return [
        Gap.v(22),
        for (var i = 0; i < 4; i++) const JourneyDriverPickSkeleton(),
        Gap.v(8),
      ];
    }
    if (_ctrl.loadFailed.value) {
      final offline = _ctrl.isOffline.value;
      return [
        JourneyEmpty3D(
          tone: ListingTone.indigo,
          compact: true,
          art: offline ? ListingArt.worldMap : ListingArt.clipboard,
          title: offline ? TaxiWaysStrings.offlineTitle : TaxiWaysStrings.loadFailed,
          body: offline ? TaxiWaysStrings.offlineBody : null,
          actionLabel: TaxiWaysStrings.retry,
          onAction: _ctrl.retry,
        ),
      ];
    }
    if (_ctrl.items.isEmpty) {
      return [
        JourneyEmpty3D(
          tone: ListingTone.indigo,
          compact: true,
          art: ListingArt.taxi,
          title: TaxiWaysStrings.noDriversMatch,
          body: TaxiWaysStrings.noDriversMatchBody,
        ),
      ];
    }
    final shown = _ctrl.items.length;
    final bestFit = _ctrl.sort.value == ChangeDriverSort.bestFit;
    return [
      _enter(
        1,
        Padding(
          padding: DS.gapInsets(l: 4, t: 14, r: 4, b: 10),
          child: Text(
            bestFit
                ? TaxiWaysStrings.bestFitFirst(widget.people, shown, _ctrl.total.value)
                : TaxiWaysStrings.showingCount(shown, _ctrl.total.value),
            style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, height: 1.35),
          ),
        ),
      ),
      for (var i = 0; i < _ctrl.items.length; i++)
        _enter(
          i + 2,
          _DriverRow(
            driver: _ctrl.items[i],
            people: widget.people,
            isCurrent: widget.current?.taxiId == _ctrl.items[i].taxiId,
            isLowest: _ctrl.isLowest(_ctrl.items[i]),
            onTap: () => _pick(_ctrl.items[i]),
          ),
        ),
      if (_ctrl.hasMore.value) _moreButton(),
      Gap.v(12),
    ];
  }

  Widget _moreButton() {
    final tone = ListingTone.indigo;
    if (_ctrl.isLoadingMore.value) {
      return SizedBox(
        height: DS.s(48),
        child: Center(
          child: SizedBox(width: DS.s(22), height: DS.s(22), child: CircularProgressIndicator(strokeWidth: 2.4, color: tone.g2)),
        ),
      );
    }
    final failed = _ctrl.moreFailed.value;
    final label = failed ? TaxiWaysStrings.retry : TaxiWaysStrings.showMore(_ctrl.remaining);
    return Tap3D(
      onTap: _ctrl.loadMore,
      label: label,
      child: SizedBox(
        height: DS.s(52),
        child: Center(child: Text(label, style: Ink3D.text(14, FontWeight.w700, tone.text))),
      ),
    );
  }
}

class _DriverRow extends StatelessWidget {
  final WayDriver driver;
  final int people;
  final bool isCurrent;
  final bool isLowest;
  final VoidCallback onTap;

  const _DriverRow({
    required this.driver,
    required this.people,
    required this.isCurrent,
    required this.isLowest,
    required this.onTap,
  });

  String _subtitle() {
    final vehicle = driver.vehicleTypeName;
    final seats = driver.seats;
    return [
      if (vehicle.isNotEmpty) vehicle,
      if (seats != null) TaxiWaysStrings.seatsCount(seats),
      if (driver.tripReplyLabel == 'app') TaxiWaysStrings.repliesInApp,
      if (driver.basedHere) TaxiWaysStrings.basedHere,
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final fare = driver.fare > 0 ? driver.groupFare(people) : null;
    final tags = [
      if (isCurrent) TaxiWaysStrings.current,
      if (isLowest) TaxiWaysStrings.lowestTag,
    ];
    final sub = _subtitle();
    return BigOptionRow(
      title: driver.driverName,
      sub: sub.isEmpty ? null : sub,
      selected: isCurrent,
      tone: ListingTone.indigo,
      onTap: onTap,
      leading: Art3D(asset: JourneyArt.forVehicle(driver.vehicleTypeName, driver.seats), size: 40),
      tag: tags.isEmpty
          ? null
          : Wrap(
              spacing: DS.gh(6),
              runSpacing: DS.gv(4),
              children: [for (final t in tags) CalmChip(t, palette: ListingPalette.forest, textSize: 12, padding: DS.sym(h: 8, v: 4))],
            ),
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (fare != null) ...[
            Text(BrowseItem.inr(fare), style: Ink3D.text(17, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            Gap.v(8),
          ],
          BigRadioDot(selected: isCurrent, tone: ListingTone.indigo),
        ],
      ),
    );
  }
}
