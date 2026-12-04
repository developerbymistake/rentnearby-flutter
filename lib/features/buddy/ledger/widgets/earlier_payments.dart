import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../widgets/paged_in_scroll.dart';
import '../controllers/trip_balances_controller.dart';
import '../models/ledger_models.dart';
import 'who_pays_card.dart';

/// Payment rows older than the balance answer (only a very long trip has them), loaded as the end comes near.
class EarlierPayments extends StatelessWidget {
  const EarlierPayments({super.key, required this.tripId, required this.balances});

  final String tripId;
  final TripBalances balances;

  @override
  Widget build(BuildContext context) {
    final c = TripBalancesController.maybeOf(tripId);
    if (c == null || balances.earlierCursor == null) return const SizedBox.shrink();
    return Obx(() {
      final pages = c.earlier.value;
      if (pages == null) return const SizedBox.shrink();
      final named = balances.withEarlierPeople(c.earlierPeople.toList());
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in pages.items) WhoPaysCard(tripId: tripId, balances: named, row: r, older: true),
          PagedInScrollTail(controller: pages),
        ],
      );
    });
  }
}
