import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../owner_core/calendar/models/calendar_models.dart';
import '../../owner_core/data/owner_error_types.dart';
import '../../owner_core/data/owner_result.dart';
import '../../owner_core/plan/gate_keys.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../strings/taxi_calendar_strings.dart';
import '../widgets/taxi_see_plus.dart';
import 'taxi_calendar_controller.dart';
import 'taxi_calendar_widgets.dart';

class TaxiReminderRow extends StatelessWidget {
  const TaxiReminderRow({super.key, required this.controller});

  final TaxiCalendarController controller;

  Future<void> _set(bool on) async {
    final r = await controller.setReminder(on);
    if (r == null || r is OwnerOk<CalendarReminder>) return;
    if (r is OwnerRefused<CalendarReminder> && OwnerRefusal.lockedKey(r) != null) {
      await controller.reload();
      return;
    }
    if (r is OwnerRefused<CalendarReminder> && r.statusCode == 429) {
      AppToast.error(OwnerSharedStrings.tooManyTries);
      return;
    }
    AppToast.error(OwnerSharedStrings.noConnection);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      controller.load.value;
      final locked = controller.reminderLocked;
      final on = controller.reminderOn.value ?? false;
      final allowed = controller.current?.reminder.allowed ?? true;
      final busy = controller.reminderBusy.value;
      final titleStyle = Ink3D.text(14, FontWeight.w600, Ink3D.title, letterSpacing: 0);
      return Container(
        key: locked ? GateKeys.softRow : null,
        padding: DS.sym(h: 14, v: 12),
        decoration: TaxiCal.card(),
        child: LayoutBuilder(builder: (context, box) {
          final button = OwnerUi.textWidth(context, OwnerSharedStrings.seePlus, Ink3D.text(12.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)) + DS.s(14) * 2 + DS.s(3);
          final room = box.maxWidth - DS.s(44) - DS.gh(12) - DS.gh(8) - button;
          final below = locked && OwnerUi.textWidth(context, TaxiCalendarStrings.morningReminder, titleStyle) > room;
          final row = Row(
            children: [
              Art3D(asset: ListingArt.alarmClock, size: 44),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(TaxiCalendarStrings.morningReminder, style: titleStyle),
                    Text(locked ? TaxiCalendarStrings.reminderLocked : TaxiCalendarStrings.reminderOn,
                        style: Ink3D.text(11.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                  ],
                ),
              ),
              if (locked && !below) ...[Gap.h(8), const TaxiSeePlus()],
              if (!locked)
                Semantics(
                  label: TaxiCalendarStrings.morningReminder,
                  toggled: on,
                  child: Switch(
                    value: on,
                    activeTrackColor: DesignColors.brandRoyal,
                    onChanged: allowed && !busy ? _set : null,
                  ),
                ),
            ],
          );
          if (!below) return row;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [row, Gap.v(8), const TaxiSeePlus(full: true)],
          );
        }),
      );
    });
  }
}
