import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../design/extra/tone_segment_control.dart';
import '../../controllers/outing_create_controller.dart';
import '../../outing_look.dart';
import '../../outing_rules.dart';
import '../../outing_strings.dart';
import '../create_strings.dart';
import '../outing_draft.dart';
import '../plan_quick_picks.dart';

/// Frames 3, 3b, 4, R1, R3: Roughly / Exact toggle (the post wizard tabs), the range calendar page and the months sheet.
class WhenStep extends StatelessWidget {
  const WhenStep({super.key, required this.c});

  final OutingCreateController c;

  static const Key toggleKey = ValueKey('when_toggle');
  static const Key datesKey = ValueKey('when_dates');
  static const Key monthsKey = ValueKey('when_months');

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

  Future<void> _pickMonths(BuildContext context) async {
    final n = await MonthsSheet.show(context, c.draft.value.months);
    if (n != null) c.setMonths(n);
  }

  Widget _exact(BuildContext context, OutingDraft d) {
    final now = c.facts.now().toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Gap.v(14),
        DateFieldPill(
          key: datesKey,
          tone: tone,
          value: d.start != null && d.end != null ? CreateFormats.range(d.start!, d.end!) : null,
          hint: OutingStrings.selectTravelDates,
          onTap: () => _pickDates(context),
        ),
        const TipsTitle(CreateStrings.quickPicks),
        QuickPickChips(
          tone: tone,
          selectedId: PlanQuickPicks.matching(d.start, d.end, now),
          picks: const [
            QuickPick(id: PlanQuickPicks.weekendId, label: OutingStrings.thisWeekend),
            QuickPick(id: PlanQuickPicks.nextWeekId, label: OutingStrings.nextWeek),
          ],
          onPick: (p) => c.quickRange(p.id),
        ),
      ],
    );
  }

  Widget _rough(BuildContext context, OutingDraft d) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(padding: DS.gapInsets(t: 14), child: const FieldLabel(OutingStrings.roughTitle, first: true)),
          Gap.v(4),
          ValueRow(
            key: monthsKey,
            tone: tone,
            title: OutingStrings.withinTheNext,
            sub: OutingStrings.travellersSeeWindow,
            value: OutingStrings.months(d.months),
            onTap: () => _pickMonths(context),
          ),
          Gap.v(6),
          InfoNote(text: OutingStrings.roughInfo(d.months), tone: tone),
        ],
      );

  @override
  Widget build(BuildContext context) => FlowBody(
        children: [
          Obx(() {
            final d = c.draft.value;
            final exact = d.dateMode == OutingDateMode.exact;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ToneSegmentControl(
                  key: toggleKey,
                  tone: tone,
                  cellHeight: 44,
                  labels: const [OutingStrings.roughly, OutingStrings.exactDate],
                  selected: exact ? 1 : 0,
                  onTap: (i) => c.setDateMode(i == 1 ? OutingDateMode.exact : OutingDateMode.rough),
                ),
                if (exact) _exact(context, d) else _rough(context, d),
              ],
            );
          }),
        ],
      );
}

/// Mock `.vrow`: white row with the tone border, title and sub-line on the left, the value and a chevron on the right.
class ValueRow extends StatelessWidget {
  const ValueRow({super.key, required this.tone, required this.title, required this.sub, required this.value, required this.onTap});

  final ListingTone tone;
  final String title;
  final String sub;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: '$title, $value',
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: Container(
            padding: DS.sym(h: 16, v: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: DS.circular(FlowLook.rowRadius),
              border: Border.all(color: tone.g2, width: DS.s(2)),
              boxShadow: FlowLook.input(),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                      Text(sub, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                    ],
                  ),
                ),
                Gap.h(10),
                Text(value, style: Ink3D.text(16, FontWeight.w700, tone.text, letterSpacing: 0)),
                Icon(Icons.expand_more_rounded, size: DS.s(22), color: tone.text),
              ],
            ),
          ),
        ),
      );
}

/// Frame R1: chips 1 to 6 months, the current one selected, Save.
class MonthsSheet extends StatefulWidget {
  const MonthsSheet({super.key, required this.initial});

  final int initial;

  static const Key saveKey = ValueKey('months_save');
  static Key chipKey(int n) => ValueKey('months_$n');

  static Future<int?> show(BuildContext context, int initial) => Sheet3D.show<int>(context, builder: (_) => MonthsSheet(initial: initial));

  @override
  State<MonthsSheet> createState() => _MonthsSheetState();
}

class _MonthsSheetState extends State<MonthsSheet> {
  late int _n = widget.initial.clamp(OutingRules.windowMonthsMin, OutingRules.windowMonthsMax);

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.plan;
    return Sheet3D(
      tone: tone,
      title: OutingStrings.withinTheNext,
      subtitle: OutingStrings.upToSixMonths,
      centerTitle: false,
      footer: GradientPillButton(
        key: MonthsSheet.saveKey,
        tone: tone,
        label: OutingStrings.save,
        height: 54,
        onTap: () => Navigator.of(context).pop(_n),
      ),
      child: Wrap(
        spacing: DS.gh(8),
        runSpacing: DS.gv(8),
        children: [
          for (var n = OutingRules.windowMonthsMin; n <= OutingRules.windowMonthsMax; n++)
            ChoicePill(key: MonthsSheet.chipKey(n), tone: tone, label: OutingStrings.months(n), selected: n == _n, onTap: () => setState(() => _n = n)),
        ],
      ),
    );
  }
}
