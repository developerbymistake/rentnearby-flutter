import 'dart:async';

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
  static const double side = 18;
  static const double gap = 12;

  @override
  State<NextUpRail> createState() => _NextUpRailState();
}

class _NextUpRailState extends State<NextUpRail> {
  bool _opening = false;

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
      case NextUpAction.myShare:
        await BuddyNavigation.openMyShare(id);
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final controller = widget.controller;
        final items = controller.items.toList();
        if (items.isEmpty) return const SizedBox.shrink();
        final tabs = controller.tabs;
        return SizedBox(
          key: NextUpRail.railKey,
          width: double.infinity,
          child: Padding(
            padding: DS.insets(l: NextUpRail.side, t: 12, r: NextUpRail.side, b: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (at, item) in items.indexed) ...[
                  if (at > 0) Gap.v(NextUpRail.gap),
                  NextUpCard(
                    item: item,
                    rows: NextUpRules.rows(item, staysOn: tabs.stays, taxiOn: tabs.taxi),
                    folded: controller.isFolded(item.tripId, at),
                    onFold: () => controller.toggleFold(item.tripId, at),
                    onOpen: () => unawaited(_go(item, item.former ? NextUpAction.myShare : NextUpAction.page)),
                    onRow: (row) => unawaited(_go(item, row.action, row)),
                  ),
                ],
              ],
            ),
          ),
        );
      });
}
