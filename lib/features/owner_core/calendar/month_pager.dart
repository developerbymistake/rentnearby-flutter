import 'package:flutter/material.dart';

import '../json/owner_dates.dart';
import '../strings/owner_shared_strings.dart';
import 'calendar_look.dart';
import 'models/calendar_models.dart';

class MonthPager extends StatelessWidget {
  const MonthPager({
    super.key,
    required this.month,
    required this.window,
    required this.today,
    required this.onMonth,
    this.onLockedNext,
  });

  final DateTime month;
  final CalendarWindow window;
  final DateTime today;
  final ValueChanged<DateTime> onMonth;
  final VoidCallback? onLockedNext;

  List<DateTime> get _months => window.months(today);

  @override
  Widget build(BuildContext context) {
    final months = _months;
    final current = OwnerDates.firstOfMonth(month);
    final index = months.indexWhere((m) => m.year == current.year && m.month == current.month);
    final canBack = index > 0;
    final canNext = index >= 0 && index < months.length - 1;
    return CalendarMonthHeader(
      title: OwnerSharedStrings.monthTitle(current),
      backLabel: 'Previous month',
      nextLabel: 'Next month',
      onBack: canBack ? () => onMonth(months[index - 1]) : null,
      onNext: canNext ? () => onMonth(months[index + 1]) : null,
      locked: !canNext && window.locked,
      onLockedTap: onLockedNext,
    );
  }
}
