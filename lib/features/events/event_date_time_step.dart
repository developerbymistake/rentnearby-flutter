import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../design/design.dart';
import '../outings/controllers/outing_create_controller.dart';
import '../outings/create/create_strings.dart';
import '../outings/create/outing_draft.dart';
import '../outings/outing_look.dart';
import '../outings/outing_strings.dart';
import 'event_time_rules.dart';

/// Frame E4: one date and a time (IST rules of [EventTimeRules]); the two fields stack at 320 dp or text 1.3.
class EventDateTimeStep extends StatefulWidget {
  const EventDateTimeStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key dateKey = ValueKey('event_date');
  static const Key timeKey = ValueKey('event_time');
  static const Key tooSoonKey = ValueKey('event_too_soon');

  @override
  State<EventDateTimeStep> createState() => _EventDateTimeStepState();
}

class _EventDateTimeStepState extends State<EventDateTimeStep> {
  final _tooSoon = false.obs;

  OutingCreateController get c => widget.c;

  Future<void> _pickDate() async {
    final now = c.facts.now();
    final first = EventTimeRules.firstDay(now);
    final current = c.draft.value.eventDate;
    final picked = await TemplateCalendarPopup.pickDate(
      context,
      initial: current != null && EventTimeRules.dayAllowed(current, now) ? current : first,
      first: first,
      last: EventTimeRules.lastDay(now),
      label: OutingStrings.date,
      art: ListingArt.calendar,
    );
    if (picked == null) return;
    c.setEventDate(picked);
    _tooSoon.value = false;
  }

  Future<void> _pickTime() async {
    final m = c.draft.value.eventMinutes ?? EventTimeRules.defaultMinutes;
    final t = await TemplateTimePopup.pick(context, initial: TimeOfDay(hour: m ~/ 60, minute: m % 60), label: OutingStrings.time, art: ListingArt.alarmClock);
    if (t == null) return;
    _tooSoon.value = !c.setEventMinutes(t.hour * 60 + t.minute);
  }

  void _quick(String id) {
    c.quickDay(id);
    _tooSoon.value = false;
  }

  String _label(String id) => switch (id) {
        EventTimeRules.today => OutingStrings.today,
        EventTimeRules.tomorrow => OutingStrings.tomorrow,
        _ => OutingStrings.thisWeekend,
      };

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.event;
    return FlowBody(
      children: [
        Obx(() {
          final d = c.draft.value;
          final now = c.facts.now();
          final day = d.eventDate;
          final m = d.eventMinutes;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FitOrWrapRow(
                minChildWidth: 140,
                children: [
                  DateFieldPill(
                    key: EventDateTimeStep.dateKey,
                    tone: tone,
                    label: OutingStrings.date,
                    value: day == null ? null : CreateFormats.day(day),
                    hint: OutingStrings.date,
                    onTap: _pickDate,
                  ),
                  DateFieldPill(
                    key: EventDateTimeStep.timeKey,
                    tone: tone,
                    label: OutingStrings.time,
                    art: ListingArt.alarmClock,
                    value: m == null ? null : CreateFormats.time(m),
                    hint: OutingStrings.time,
                    onTap: _pickTime,
                  ),
                ],
              ),
              if (_tooSoon.value || (day != null && m != null && !EventTimeRules.isValid(day, m, now)))
                FieldMessage(key: EventDateTimeStep.tooSoonKey, error: CreateStrings.timeTooSoon),
              const TipsTitle(CreateStrings.quickPicks),
              QuickPickChips(
                tone: tone,
                selectedId: EventTimeRules.matching(day, now),
                picks: [for (final id in EventTimeRules.picks(now)) QuickPick(id: id, label: _label(id))],
                onPick: (p) => _quick(p.id),
              ),
            ],
          );
        }),
      ],
    );
  }
}
