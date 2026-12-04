import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../buddy/buddy_navigation.dart';
import '../../outings/outing_nav.dart';
import '../../social/shared/social_nav.dart';
import '../../trip/travel_find.dart';
import '../../trip/trip_navigation.dart';
import 'next_up_card.dart';
import 'next_up_controller.dart';
import 'next_up_models.dart';
import 'next_up_rows.dart';

class NextUpRail extends StatefulWidget {
  const NextUpRail({super.key, required this.controller});

  final NextUpController controller;

  static const Key railKey = ValueKey('next_up_rail');
  static const Key dotsKey = ValueKey('next_up_dots');

  static Key dotKey(int i, {required bool on}) => ValueKey('next_up_dot_${i}_${on ? 'on' : 'off'}');

  static const double side = 18;
  static const double gap = 10;
  static const double peek = 28;

  @override
  State<NextUpRail> createState() => _NextUpRailState();
}

class _NextUpRailState extends State<NextUpRail> {
  final ScrollController _scroll = ScrollController();
  final ValueNotifier<int> _page = ValueNotifier<int>(0);
  double _stride = 0;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _page.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients || _stride <= 0) return;
    final p = _scroll.position;
    final atEnd = p.maxScrollExtent > 0 && p.pixels >= p.maxScrollExtent - 1;
    _page.value = atEnd ? widget.controller.items.length - 1 : math.max(0, (p.pixels / _stride).round());
  }

  Future<void> _go(NextUpItem item, NextUpAction action, [NextUpRow? row]) async {
    if (_opening) return;
    _opening = true;
    // Held here: the card may be gone when the route returns.
    final controller = widget.controller;
    try {
      await _open(item, action, row);
    } finally {
      _opening = false;
      unawaited(controller.load());
    }
  }

  Future<void> _open(NextUpItem item, NextUpAction action, NextUpRow? row) async {
    final id = item.tripId;
    final lat = item.latitude, lng = item.longitude, city = item.cityName;
    switch (action) {
      case NextUpAction.page:
        await OutingNav.openPage<dynamic>(id);
      case NextUpAction.requests:
        await OutingNav.openPage<dynamic>(id, openRequests: true);
      case NextUpAction.stayFlow:
        await TripNavigation.openStayFlowById(context, id);
      case NextUpAction.stayReplies:
        await TripNavigation.openReplies(id, enquiryId: row?.enquiryId);
      case NextUpAction.stayEnquiry || NextUpAction.taxiEnquiry:
        await TripNavigation.openMyEnquiries(enquiryId: row?.enquiryId);
      case NextUpAction.stayList:
        if (lat == null || lng == null || city.isEmpty) {
          await OutingNav.openPage<dynamic>(id);
        } else {
          await TravelFind.stay(cityName: city, lat: lat, lng: lng);
        }
      case NextUpAction.taxiFlow:
        await TripNavigation.openTaxiFlowById(context, id);
      case NextUpAction.taxiList:
        if (lat == null || lng == null || city.isEmpty) {
          await OutingNav.openPage<dynamic>(id);
        } else {
          await TravelFind.taxi(cityName: city, lat: lat, lng: lng);
        }
      case NextUpAction.taxiStatus:
        await TripNavigation.openTaxiStatus(tripId: id, requestId: row?.requestId ?? '');
      case NextUpAction.chat:
        await SocialNav.openTripChat(id);
      case NextUpAction.expenses:
        await BuddyNavigation.openExpenses(id);
      case NextUpAction.settleUp:
        await BuddyNavigation.openSettleUp(id);
      case NextUpAction.moneySummary:
        await BuddyNavigation.openMoneySummary(id);
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final items = widget.controller.items.toList();
        if (items.isEmpty) return const SizedBox.shrink();
        final tabs = widget.controller.tabs;
        Widget card(NextUpItem item) => NextUpCard(
              item: item,
              rows: NextUpRules.rows(item, staysOn: tabs.stays, taxiOn: tabs.taxi),
              oneLineTitle: items.length > 1,
              onOpen: () => unawaited(_go(item, NextUpAction.page)),
              onRow: (row) => unawaited(_go(item, row.action, row)),
            );
        return SizedBox(
          key: NextUpRail.railKey,
          width: double.infinity,
          child: items.length == 1
              ? Padding(padding: DS.insets(l: NextUpRail.side, t: 12, r: NextUpRail.side, b: 8), child: card(items.single))
              : _many(items, card),
        );
      });

  Widget _many(List<NextUpItem> items, Widget Function(NextUpItem) card) => LayoutBuilder(builder: (context, box) {
        final side = DS.s(NextUpRail.side);
        final gap = DS.s(NextUpRail.gap);
        final width = box.maxWidth - side - gap - DS.s(NextUpRail.peek);
        _stride = width + gap;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              physics: _CardSnapPhysics(stride: _stride),
              clipBehavior: Clip.none,
              padding: EdgeInsets.fromLTRB(side, DS.s(12), side, DS.s(16)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    SizedBox(width: width, child: card(items[i])),
                  ],
                ],
              ),
            ),
            ValueListenableBuilder<int>(
              valueListenable: _page,
              builder: (_, page, _) => _dots(items.length, math.min(page, items.length - 1)),
            ),
          ],
        );
      });

  Widget _dots(int count, int on) => Padding(
        key: NextUpRail.dotsKey,
        padding: DS.insets(b: 4),
        child: Semantics(
          label: '${on + 1} of $count',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                Padding(
                  padding: DS.sym(h: 3),
                  child: Container(
                    key: NextUpRail.dotKey(i, on: i == on),
                    width: DS.s(i == on ? 20 : 8),
                    height: DS.s(8),
                    decoration: BoxDecoration(
                      color: i == on ? ListingPalette.coral.g2 : ListingPalette.indigo.line,
                      borderRadius: DS.circular(8),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _CardSnapPhysics extends ScrollPhysics {
  const _CardSnapPhysics({required this.stride, super.parent});

  final double stride;

  @override
  _CardSnapPhysics applyTo(ScrollPhysics? ancestor) => _CardSnapPhysics(stride: stride, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if (position.outOfRange) return super.createBallisticSimulation(position, velocity);
    final tolerance = toleranceFor(position);
    var page = position.pixels / stride;
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    final target = (page.roundToDouble() * stride).clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
    if ((target - position.pixels).abs() < tolerance.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: tolerance);
  }

  @override
  bool get allowImplicitScrolling => false;
}
