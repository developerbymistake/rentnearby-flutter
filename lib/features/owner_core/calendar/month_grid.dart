import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/tokens/owner_tokens.dart';
import '../look/owner_look.dart';
import 'calendar_look.dart';
import 'month_grid_data.dart';

class MonthGrid extends StatelessWidget {
  const MonthGrid({super.key, required this.cells, required this.weekdays, this.selected, this.onTap});

  final List<DayCell> cells;
  final List<String> weekdays;
  final DateTime? selected;
  final ValueChanged<DayCell>? onTap;

  static CalFill fillOf(DayCell c) {
    if (!c.inMonth) return CalFill.none;
    if (c.appCount > 0) return CalFill.stayApp;
    if (c.ownCount > 0) return CalFill.stayOwn;
    if (c.blocked) return CalFill.blocked;
    if (c.specialPrice) return CalFill.special;
    return CalFill.none;
  }

  static bool _muted(DayCell c) => c.isPast || c.outsideWindow;

  static bool _joined(DayCell a, DayCell b) => fillOf(a) != CalFill.none && fillOf(a) == fillOf(b) && _muted(a) == _muted(b);

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var r = 0; r < cells.length ~/ 7; r++) {
      final week = cells.sublist(r * 7, r * 7 + 7);
      if (r >= 4 && week.every((c) => !c.inMonth)) continue;
      rows.add(Padding(
        padding: EdgeInsets.only(top: DS.gv(6)),
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _DayBox(
                  cell: week[i],
                  selected: _isSelected(week[i]),
                  onTap: onTap,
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
      children: [CalendarWeekdays(weekdays: weekdays), ...rows],
    );
  }

  bool _isSelected(DayCell c) {
    final s = selected;
    return s != null && c.inMonth && c.date.year == s.year && c.date.month == s.month && c.date.day == s.day;
  }
}

class _DayBox extends StatelessWidget {
  const _DayBox({required this.cell, required this.selected, required this.joinLeft, required this.joinRight, this.onTap});

  final DayCell cell;
  final bool selected;
  final bool joinLeft;
  final bool joinRight;
  final ValueChanged<DayCell>? onTap;

  @override
  Widget build(BuildContext context) {
    if (!cell.inMonth) return SizedBox(height: DS.s(CalendarDayCell.height));
    final fill = MonthGrid.fillOf(cell);
    Widget box = CalendarDayCell(
      day: cell.date.day,
      fill: fill,
      joinLeft: joinLeft,
      joinRight: joinRight,
      today: cell.isToday,
      selected: selected,
      muted: cell.isPast || cell.outsideWindow,
      rupee: cell.specialPrice,
      dots: [
        if (cell.ownCount > 0 && fill != CalFill.stayOwn) OwnerTokens.calStayOwn,
        if (cell.onlyCancelled) OwnerLook.cancelled,
      ],
    );
    if (cell.tappable && onTap != null) {
      box = InkWell(borderRadius: DS.circular(20), onTap: () => onTap!(cell), child: box);
    }
    return Semantics(button: cell.tappable, label: '${cell.date.day}', child: box);
  }
}
