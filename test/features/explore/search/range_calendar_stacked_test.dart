import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/explore/search/explore_search_screen.dart';
import 'package:bakhli/features/explore/search/search_strings.dart';
import 'package:bakhli/features/outings/outing_rules.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/real_phone.dart';

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

Finder _day(DateTime month, int day) => find.descendant(of: find.byKey(TemplateCalendarGrid.monthKey(month.year, month.month)), matching: find.text('$day'));

Future<void> _tapDay(WidgetTester t, DateTime month, int day) async {
  await t.ensureVisible(_day(month, day));
  await t.pump();
  await t.tap(_day(month, day));
  await t.pump();
}

Widget _host(void Function(DateTimeRange?) onDone) => Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async => onDone(await SearchPickers.dates(context, null)),
            child: const Text('open'),
          ),
        ),
      ),
    );

void main() {
  testWidgets('S5a: stacked months from today, weekday row once, today ringed, past days off, Save off', (t) async {
    await pumpPhone(t, _host((_) {}));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final today = _today();
    final month = DateTime(today.year, today.month);
    expect(find.text(SearchStrings.startEnd), findsOneWidget);
    expect(find.text('Mon'), findsOneWidget, reason: 'one weekday row for every month');
    expect(find.byKey(TemplateCalendarGrid.monthKey(month.year, month.month)), findsOneWidget);
    final next = DateTime(month.year, month.month + 1);
    expect(find.byKey(TemplateCalendarGrid.monthKey(next.year, next.month)), findsOneWidget, reason: 'the next month is under the first in one scroll');
    expect(find.byIcon(Icons.chevron_left_rounded), findsNothing, reason: 'no month arrows in the stacked mode');
    final save = t.widget<Tap3D>(find.byKey(RangeCalendarPage.saveKey));
    expect(save.onTap, isNull);
    if (today.day > 1) {
      final past = t.widget<GestureDetector>(find.ancestor(of: _day(month, today.day - 1), matching: find.byType(GestureDetector)).first);
      expect(past.onTap, isNull, reason: 'a past day cannot be picked');
    }
  });

  testWidgets('S5b / S5c: first tap = start, second = end, band between, Save returns the range', (t) async {
    DateTimeRange? got;
    await pumpPhone(t, _host((r) => got = r));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final next = DateTime(_today().year, _today().month + 1);
    await _tapDay(t, next, 11);
    expect(find.textContaining('End Date'), findsOneWidget, reason: 'S5b header "Mon 11 – End Date"');
    expect(t.widget<Tap3D>(find.byKey(RangeCalendarPage.saveKey)).onTap, isNull, reason: 'Save waits for both ends');
    await _tapDay(t, next, 26);
    expect(find.textContaining('End Date'), findsNothing);
    expect(t.widget<Tap3D>(find.byKey(RangeCalendarPage.saveKey)).onTap, isNotNull);
    await t.tap(find.byKey(RangeCalendarPage.saveKey));
    await t.pumpAndSettle();
    expect(got, DateTimeRange(start: DateTime(next.year, next.month, 11), end: DateTime(next.year, next.month, 26)));
  });

  testWidgets('a tap before the start restarts the range; a tap on the start clears it', (t) async {
    await pumpPhone(t, _host((_) {}));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final next = DateTime(_today().year, _today().month + 1);
    await _tapDay(t, next, 20);
    await _tapDay(t, next, 12);
    expect(find.textContaining('End Date'), findsOneWidget, reason: 'the earlier day became the new start');
    await _tapDay(t, next, 12);
    expect(find.text(SearchStrings.startEnd), findsOneWidget);
  });

  testWidgets('search has no night cap: a long range is never refused', (t) async {
    await pumpPhone(t, _host((_) {}));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final next = DateTime(_today().year, _today().month + 1);
    await _tapDay(t, next, 1);
    await _tapDay(t, next, 28);
    expect(find.byKey(RangeCalendarPage.noteKey), findsNothing);
    expect(t.widget<Tap3D>(find.byKey(RangeCalendarPage.saveKey)).onTap, isNotNull);
    expect(SearchPickers.spanCapDays, greaterThan(OutingRules.exactStartAheadDays));
  });

  testWidgets('the stacked list is lazy: the last month is not built until scrolled to', (t) async {
    await pumpPhone(t, _host((_) {}));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final last = _today().add(const Duration(days: OutingRules.exactStartAheadDays));
    expect(find.byKey(TemplateCalendarGrid.monthKey(last.year, last.month)), findsNothing);
  });

  testWidgets('the paged mode (create frame 3b) keeps the arrows and one month', (t) async {
    final first = _today();
    await pumpPhone(
      t,
      RangeCalendarPage(
        tone: ListingTone.indigo,
        first: first,
        last: first.add(const Duration(days: 365)),
        maxNights: 5,
        title: 'Select range',
        saveLabel: 'Save',
        tooLongNote: (_) => 'too long',
        formatRange: (a, b) => 'x',
      ),
    );
    expect(find.byIcon(Icons.chevron_left_rounded), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    expect(find.byKey(TemplateCalendarGrid.monthKey(first.year, first.month)), findsNothing);
  });

  for (final (size, scale) in [(const Size(320, 640), 1.3), (const Size(392, 800), 1.0)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $scale', (t) async {
      await pumpPhone(t, SearchPickers.calendarPage(now: DateTime.now()), size: size, textScale: scale);
      expect(t.takeException(), isNull);
    });
  }
}
