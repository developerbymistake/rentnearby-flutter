import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

import 'taxi_dates_strings.dart';

/// One trip date of the sightseeing step (frames 14b / 14d): date cell, weekday, the shared places of that day.
class TaxiDateRow {
  const TaxiDateRow({required this.date, this.places = const [], this.past = false});

  final DateTime date;
  final List<String> places;
  final bool past;

  /// Rows of the trip dates; [placesByDate] holds the places of manual days (only when shared).
  static List<TaxiDateRow> of(List<DateTime> dates, {required bool Function(DateTime d) isPast, Map<DateTime, List<String>> placesByDate = const {}}) => [
        for (final d in dates) TaxiDateRow(date: d, past: isPast(d), places: placesByDate[d] ?? const []),
      ];
}

class TaxiDateRows extends StatelessWidget {
  const TaxiDateRows({super.key, required this.rows, required this.selected, required this.onToggle, required this.tone});

  final List<TaxiDateRow> rows;
  final Set<DateTime> selected;
  final ValueChanged<DateTime> onToggle;
  final ListingTone tone;

  static Key keyOf(DateTime d) => ValueKey('taxi_date_${d.year}_${d.month}_${d.day}');

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in rows)
            ChoiceRadioCard(
              key: keyOf(r.date),
              tone: tone,
              title: TaxiDatesStrings.weekday(r.date),
              sub: r.past ? TaxiDatesStrings.dayPassed : (r.places.isEmpty ? TaxiDatesStrings.taxiStays : '${TaxiDatesStrings.taxiStays} · ${r.places.join(', ')}'),
              selected: !r.past && selected.contains(r.date),
              leading: TaxiDateCell(date: r.date, tone: tone, dim: r.past),
              onTap: r.past ? null : () => onToggle(r.date),
            ),
        ],
      );
}

/// Date cell (mock `.dcell`): 62 square, radius 16, tone tint, month on top and the day number.
class TaxiDateCell extends StatelessWidget {
  const TaxiDateCell({super.key, required this.date, required this.tone, this.dim = false});

  final DateTime date;
  final ListingTone tone;
  final bool dim;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Opacity(
          opacity: dim ? 0.55 : 1,
          child: Container(
            width: DS.s(62),
            height: DS.s(62),
            decoration: BoxDecoration(color: tone.tint, borderRadius: DS.circular(16)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(TaxiDatesStrings.month(date), style: Ink3D.text(11, FontWeight.w600, tone.text, height: 1.05, letterSpacing: 0)),
                  Text('${date.day}', style: Ink3D.text(20, FontWeight.w700, tone.text, height: 1.05, letterSpacing: 0)),
                ],
              ),
            ),
          ),
        ),
      );
}
