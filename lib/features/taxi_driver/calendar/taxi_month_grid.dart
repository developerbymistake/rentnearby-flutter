import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/tokens/owner_tokens.dart';
import '../../owner_core/calendar/calendar_look.dart';
import '../../owner_core/calendar/models/calendar_models.dart';
import '../../owner_core/calendar/month_grid_data.dart';
import '../../owner_core/json/owner_dates.dart';
import '../../owner_core/look/owner_look.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../strings/taxi_availability_strings.dart';
import '../strings/taxi_calendar_strings.dart';

class TaxiMonthGrid extends StatelessWidget {
  const TaxiMonthGrid({super.key, required this.cells, this.selected, this.onTap, this.offDays = const {}});

  final List<DayCell> cells;
  final DateTime? selected;
  final ValueChanged<DayCell>? onTap;
  final Set<String> offDays;

  bool _off(DayCell c) => c.inMonth && !c.isPast && !c.outsideWindow && offDays.contains(OwnerDates.dayText(c.date));

  CalFill _fill(DayCell c) => TaxiDayBox.fillOf(c, off: _off(c));

  bool _joined(DayCell a, DayCell b) =>
      _fill(a) != CalFill.none && _fill(a) == _fill(b) && (a.isPast || a.outsideWindow) == (b.isPast || b.outsideWindow);

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var r = 0; r < cells.length ~/ 7; r++) {
      final week = cells.sublist(r * 7, r * 7 + 7);
      if (week.every((c) => !c.inMonth)) continue;
      rows.add(Padding(
        padding: EdgeInsets.only(top: DS.gv(6)),
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: TaxiDayBox(
                  cell: week[i],
                  selected: _isSelected(week[i]),
                  onTap: onTap,
                  off: _off(week[i]),
                  joinLeft: i > 0 && _joined(week[i - 1], week[i]),
                  joinRight: i < 6 && _joined(week[i], week[i + 1]),
                ),
              ),
          ],
        ),
      ));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [const CalendarWeekdays(weekdays: OwnerSharedStrings.weekdays), ...rows],
    );
  }

  bool _isSelected(DayCell c) {
    final s = selected;
    return s != null && c.inMonth && c.date.year == s.year && c.date.month == s.month && c.date.day == s.day;
  }
}

class TaxiDayBox extends StatelessWidget {
  const TaxiDayBox({super.key, required this.cell, required this.selected, this.onTap, this.off = false, this.joinLeft = false, this.joinRight = false});

  final DayCell cell;
  final bool selected;
  final ValueChanged<DayCell>? onTap;
  final bool off;
  final bool joinLeft;
  final bool joinRight;

  static CalFill fillOf(DayCell c, {bool off = false}) {
    if (!c.inMonth) return CalFill.none;
    if (off) return CalFill.off;
    if (c.appCount > 0) return CalFill.driverApp;
    if (c.festivalName != null) return CalFill.festival;
    return CalFill.none;
  }

  static String semanticsOf(DayCell c, {bool off = false}) {
    final parts = <String>['${c.date.day} ${OwnerSharedStrings.months[c.date.month - 1]}'];
    if (off) parts.add(TaxiAvailabilityStrings.legendOff);
    if (c.appCount > 0) parts.add('${c.appCount} ${TaxiCalendarStrings.legendFromApp}');
    if (c.ownCount > 0) parts.add('${c.ownCount} ${TaxiCalendarStrings.legendAddedByYou}');
    if (c.festivalName != null) parts.add(c.festivalName!);
    return parts.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    if (!cell.inMonth) return SizedBox(height: DS.s(CalendarDayCell.height));
    final fill = fillOf(cell, off: off);
    Widget box = CalendarDayCell(
      day: cell.date.day,
      fill: fill,
      joinLeft: joinLeft,
      joinRight: joinRight,
      today: cell.isToday,
      selected: selected,
      muted: cell.isPast || cell.outsideWindow,
      festivalLine: cell.festivalName != null && fill != CalFill.festival,
      dots: [
        if (cell.ownCount > 0) OwnerTokens.calDriverOwn,
        if (cell.appCount > 0 && fill != CalFill.driverApp) OwnerTokens.calDriverApp,
        if (cell.onlyCancelled) OwnerLook.cancelled,
      ],
    );
    if (onTap != null) box = InkWell(borderRadius: DS.circular(20), onTap: () => onTap!(cell), child: box);
    return Semantics(button: onTap != null, label: semanticsOf(cell, off: off), excludeSemantics: true, child: box);
  }
}

class TaxiLegend extends StatelessWidget {
  const TaxiLegend({super.key});

  @override
  Widget build(BuildContext context) => const CalendarLegend(items: [
        CalendarLegendItem(TaxiCalendarStrings.legendFromApp, CalFill.driverApp),
        CalendarLegendItem(TaxiCalendarStrings.legendAddedByYou, CalFill.none, color: OwnerTokens.calDriverOwn),
        CalendarLegendItem(TaxiAvailabilityStrings.legendOff, CalFill.off, ring: OwnerTokens.calDriverOwn),
        CalendarLegendItem(TaxiCalendarStrings.legendFestival, CalFill.festival),
      ]);
}

class TaxiMonthChips extends StatelessWidget {
  const TaxiMonthChips({super.key, required this.month, required this.window, required this.today, required this.onMonth});

  final DateTime month;
  final CalendarWindow window;
  final DateTime today;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final months = window.months(today);
    if (months.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: DS.s(40),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: months.length,
        itemBuilder: (context, i) {
          final m = months[i];
          final on = m.year == month.year && m.month == month.month;
          final name = OwnerSharedStrings.monthsShort[m.month - 1];
          return Padding(
            padding: EdgeInsets.only(right: DS.gh(8)),
            child: Semantics(
              button: true,
              selected: on,
              label: OwnerSharedStrings.months[m.month - 1],
              excludeSemantics: true,
              child: InkWell(
                onTap: () => onMonth(m),
                borderRadius: DS.circular(18),
                child: Container(
                  alignment: Alignment.center,
                  padding: DS.sym(h: 14),
                  decoration: BoxDecoration(
                    gradient: on ? OwnerUi.tone.gradient : null,
                    color: on ? null : DesignColors.surface,
                    borderRadius: DS.circular(18),
                    boxShadow: DS.shadows(ShadowTokens.elev1),
                  ),
                  child: Text(name, style: Ink3D.text(12, FontWeight.w700, on ? DesignColors.onPrimary : Ink3D.title, letterSpacing: 0)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class TaxiMonthPager extends StatelessWidget {
  const TaxiMonthPager({super.key, required this.month, required this.window, required this.today, required this.onMonth});

  final DateTime month;
  final CalendarWindow window;
  final DateTime today;
  final ValueChanged<DateTime> onMonth;

  @override
  Widget build(BuildContext context) {
    final months = window.months(today);
    final current = OwnerDates.firstOfMonth(month);
    final index = months.indexWhere((m) => m.year == current.year && m.month == current.month);
    final canBack = index > 0;
    final canNext = index >= 0 && index < months.length - 1;
    return CalendarMonthHeader(
      title: OwnerSharedStrings.monthTitle(current),
      backLabel: TaxiCalendarStrings.previousMonth,
      nextLabel: TaxiCalendarStrings.nextMonth,
      lockedLabel: TaxiCalendarStrings.nextMonthPlus,
      onBack: canBack ? () => onMonth(months[index - 1]) : null,
      onNext: canNext ? () => onMonth(months[index + 1]) : null,
      locked: !canNext && window.locked,
    );
  }
}
