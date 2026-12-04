import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../owner_core/calendar/calendar_api.dart';
import '../../owner_core/calendar/models/calendar_models.dart';
import '../../owner_core/data/owner_result.dart';
import '../../owner_core/plan/gate_keys.dart';
import '../../owner_core/plan/plan_gate.dart';
import '../../owner_core/plan/plan_keys.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../strings/stay_gate_strings_work.dart';
import '../strings/stay_reminder_strings.dart';
import '../widgets/stay_widgets.dart';

/// Last known reminder state; the calendar screen sets it from its month read (C1).
abstract final class StayReminderState {
  static final value = Rxn<CalendarReminder>();
  static CalendarApi api = const CalendarApi('/stays/me/calendar');

  static void reset() {
    value.value = null;
    api = const CalendarApi('/stays/me/calendar');
  }
}

class StayReminderRow extends StatefulWidget {
  const StayReminderRow({super.key});

  @override
  State<StayReminderRow> createState() => _StayReminderRowState();
}

class _StayReminderRowState extends State<StayReminderRow> {
  bool _busy = false;

  bool get _allowed {
    final known = StayReminderState.value.value;
    if (known != null) return known.allowed || !PlanGate.paymentOn;
    return !PlanGate.paymentOn || PlanGate.on(PlanKey.reminders);
  }

  Future<void> _toggle(bool on) async {
    if (_busy) return;
    final before = StayReminderState.value.value ?? CalendarReminder(allowed: _allowed, on: !on);
    setState(() => _busy = true);
    StayReminderState.value.value = CalendarReminder(allowed: before.allowed, on: on);
    try {
      final r = await StayReminderState.api.reminder(on);
      if (!mounted) return;
      switch (r) {
        case OwnerOk(:final value):
          StayReminderState.value.value = value;
        case OwnerRefused(:final message):
          StayReminderState.value.value = before;
          AppToast.error(message == null || message.isEmpty ? OwnerSharedStrings.noConnection : message);
        case OwnerOffline():
          StayReminderState.value.value = before;
          AppToast.error(OwnerSharedStrings.noConnection);
        case OwnerFailed():
          StayReminderState.value.value = before;
          AppToast.error(OwnerSharedStrings.noConnection);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final state = StayReminderState.value.value;
      final allowed = _allowed;
      if (PlanGate.canUpgrade && !allowed) {
        return PlainCard(
          margin: DS.insets(l: 18, r: 18, t: 10),
          child: InkWell(
            key: GateKeys.softRow,
            onTap: PlanGate.seePlus,
            child: Row(children: [
              ExcludeSemantics(child: Art3D(asset: ListingArt.locked, size: 30)),
              Gap.h(12),
              Expanded(child: _words(StayGateStringsWork.reminderLocked)),
              Gap.h(8),
              KeyedSubtree(key: GateKeys.seePlus, child: StayPill(label: OwnerSharedStrings.seePlus, kind: StayPillKind.indigo, onTap: PlanGate.seePlus)),
            ]),
          ),
        );
      }
      final on = state?.on ?? false;
      return PlainCard(
        margin: DS.insets(l: 18, r: 18, t: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              ExcludeSemantics(child: Art3D(asset: ListingArt.alarmClock, size: 30)),
              Gap.h(12),
              Expanded(child: _words(StayReminderStrings.sub)),
              Semantics(
                toggled: on,
                label: StayReminderStrings.title,
                child: Switch(value: on, activeTrackColor: DesignColors.brandRoyal, onChanged: _busy ? null : _toggle),
              ),
            ]),
            Padding(
              padding: EdgeInsets.only(top: DS.gv(6)),
              child: Text(StayReminderStrings.needsNotifications, style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
            ),
          ],
        ),
      );
    });
  }

  Widget _words(String sub) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(StayReminderStrings.title, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
        Text(sub, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
      ]);
}
