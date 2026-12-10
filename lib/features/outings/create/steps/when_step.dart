import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../controllers/outing_create_controller.dart';
import '../../outing_look.dart';
import '../../outing_rules.dart';
import '../../outing_strings.dart';
import '../create_strings.dart';
import '../outing_draft.dart';

/// "Date and people": the exact dates (range calendar page) and how many can join.
class WhenStep extends StatelessWidget {
  const WhenStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key datesKey = ValueKey('when_dates');

  static ListingTone get tone => OutingLook.plan;

  static DateTime _today(DateTime now) => DateTime(now.year, now.month, now.day);

  /// Frame 3b / R3 page (also built by the `/outing-calendar` route).
  static RangeCalendarPage calendarPage({DateTime? start, DateTime? end, required DateTime now}) {
    final today = _today(now);
    return RangeCalendarPage(
      tone: tone,
      initialStart: start,
      initialEnd: end,
      first: today,
      last: today.add(const Duration(days: OutingRules.exactStartAheadDays)),
      maxNights: OutingRules.maxNights,
      title: CreateStrings.selectRange,
      saveLabel: OutingStrings.save,
      tooLongNote: (d) => OutingStrings.maxNightsLine(CreateFormats.dayFirst(d)),
      formatRange: (s, e) => s == null ? OutingStrings.selectTravelDates : (e == null ? CreateFormats.day(s) : CreateFormats.range(s, e)),
    );
  }

  Future<void> _pickDates(BuildContext context) async {
    final d = c.draft.value;
    final r = await RangeCalendarPage.open(context, calendarPage(start: d.start, end: d.end, now: c.facts.now().toLocal()));
    if (r != null) c.setRange(r.start, r.end);
  }

  @override
  Widget build(BuildContext context) => FlowBody(
        children: [
          Obx(() {
            final d = c.draft.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DateFieldPill(
                  key: datesKey,
                  tone: tone,
                  label: OutingStrings.date,
                  value: d.start != null && d.end != null ? CreateFormats.range(d.start!, d.end!) : null,
                  hint: OutingStrings.selectTravelDates,
                  onTap: () => _pickDates(context),
                ),
                Gap.v(26),
                const FieldLabel(OutingStrings.people, first: true),
                Gap.v(14),
                Center(
                  child: GlossyCountSlider(
                    value: d.seats,
                    min: OutingRules.seatsMin,
                    max: OutingRules.seatsMax,
                    tone: tone,
                    unitLabel: OutingStrings.people,
                    onChanged: (_) {},
                    onChangeEnd: c.setSeats,
                  ),
                ),
              ],
            );
          }),
        ],
      );
}
