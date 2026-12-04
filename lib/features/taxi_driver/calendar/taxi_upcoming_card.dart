import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_routes.dart';
import '../../../design/design.dart';
import '../../owner_core/calendar/models/calendar_models.dart';
import '../../owner_core/home/owner_home_models.dart';
import '../../owner_core/plan/plan_gate.dart';
import '../../owner_core/plan/plan_keys.dart';
import '../../owner_core/plan/soft_lock.dart';
import '../../owner_core/sheets/owner_states.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../home/taxi_driver_home_controller.dart';
import '../strings/taxi_calendar_strings.dart';
import '../strings/taxi_home_strings.dart';
import '../taxi_driver_deps.dart';
import 'taxi_calendar_controller.dart';
import 'taxi_calendar_widgets.dart';
import 'taxi_trip_sheet.dart';
import 'taxi_trip_text.dart';

abstract final class TaxiUpcomingWords {
  static String window({int? labelDays}) {
    final months = PlanGate.limit(PlanKey.monthsAhead);
    if (months > 0) return TaxiCalendarStrings.nextMonths(months);
    return TaxiCalendarStrings.nextDays(labelDays ?? PlanGate.limit(PlanKey.upcomingDays));
  }

  static int get plusMonths => PlanKeys.plusSeed[PlanKey.monthsAhead] ?? 6;
}

abstract final class TaxiAddTrip {
  static Future<void> fromAnywhere(BuildContext context) async {
    final c = TaxiCalendarController.acquire();
    try {
      if (c.current == null) c.open(c.serverToday).ignore();
      await TaxiTripSheet.show(context, controller: c, date: c.serverToday);
    } finally {
      TaxiCalendarController.release();
    }
  }
}

class TaxiUpcomingCard extends StatelessWidget {
  const TaxiUpcomingCard({super.key});

  static OwnerLoad<OwnerUpcoming> _read(TaxiDriverHomeController home) => switch (home.load.value) {
        OwnerLoadData<OwnerHomeDto>(:final value, :final stale) => OwnerLoadData(value.upcoming, stale: stale),
        OwnerLoadLoading<OwnerHomeDto>() => const OwnerLoadLoading(),
        _ => const OwnerLoadError(),
      };

  @override
  Widget build(BuildContext context) {
    final home = TaxiDriverHomeController.maybe;
    if (home == null) return const TaxiUpcomingCardView(load: OwnerLoadLoading());
    return Obx(() => TaxiUpcomingCardView(load: _read(home)));
  }
}

class TaxiUpcomingCardView extends StatelessWidget {
  const TaxiUpcomingCardView({super.key, required this.load});

  final OwnerLoad<OwnerUpcoming> load;

  @override
  Widget build(BuildContext context) {
    final up = load.valueOrNull;
    final windowText = TaxiUpcomingWords.window(labelDays: up?.windowLabelDays);
    final margin = DS.insets(l: 18, t: 8, r: 18);
    final Widget body;
    if (up == null) {
      if (load is! OwnerLoadLoading<OwnerUpcoming>) return const SizedBox.shrink();
      body = Padding(
        padding: margin,
        child: Column(children: [
          for (var i = 0; i < 3; i++) ...[SkeletonBox(height: DS.s(64), radius: DS.radius(16)), Gap.v(8)],
        ]),
      );
    } else {
      final lockDay = up.beyondWindowAppCount > 0 && PlanGate.canUpgrade ? up.window.upcomingTo ?? up.beyondWindowFirstDate : null;
      final items = <Widget>[
        for (final e in up.rows) _row(e),
        if (lockDay != null)
          Padding(
            padding: DS.all(6),
            child: SoftLock.row(text: TaxiCalendarStrings.afterWindow(lockDay, up.beyondWindowAppCount, TaxiUpcomingWords.plusMonths), taxi: true, gold: true),
          ),
      ];
      body = items.isEmpty
          ? OwnerEmptyLine(text: TaxiHomeStrings.noUpcoming, art: ListingArt.calendar, margin: margin)
          : OwnerCard(
              margin: margin,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, color: Ink3D.line),
                    items[i],
                  ],
                ],
              ),
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OwnerSectionTitle(
          title: TaxiCalendarStrings.upcomingBookings,
          meter: windowText.isEmpty ? null : windowText,
          link: '${TaxiCalendarStrings.seeAll} ›',
          onLink: () => Get.toNamed(AppRoutes.taxiUpcoming),
        ),
        body,
      ],
    );
  }

  Widget _row(CalendarEntry e) {
    final f = e.finalAmount;
    return TaxiTripRow(
      entry: e,
      line: TaxiTripText.upcomingLine(e),
      trailing: f == null ? null : TaxiAmount(amount: f),
      onTap: () => TaxiDriverDeps.openEntry(e.id),
    );
  }
}
