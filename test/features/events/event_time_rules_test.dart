import 'package:bakhli/features/events/event_time_rules.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime ist(int y, int m, int d, int h, int min) => DateTime.utc(y, m, d, h, min).subtract(EventTimeRules.ist);

void main() {
  group('E4 time rules on the IST clock', () {
    test('the event instant is the IST wall time', () {
      expect(EventTimeRules.eventAt(DateTime(2026, 12, 7), 18 * 60), DateTime.utc(2026, 12, 7, 12, 30));
    });

    test('15 minutes lead and 180 days ahead', () {
      final now = ist(2026, 12, 2, 10, 0);
      final today = DateTime(2026, 12, 2);
      expect(EventTimeRules.isValid(today, 10 * 60 + 10, now), isFalse);
      expect(EventTimeRules.isValid(today, 10 * 60 + 15, now), isTrue);
      expect(EventTimeRules.dayAllowed(today.add(const Duration(days: 180)), now), isTrue);
      expect(EventTimeRules.dayAllowed(today.add(const Duration(days: 181)), now), isFalse);
      expect(EventTimeRules.dayAllowed(today.subtract(const Duration(days: 1)), now), isFalse);
    });

    test('Today is offered until 21:45 IST, then the first day is tomorrow', () {
      expect(EventTimeRules.todayOpen(ist(2026, 12, 2, 21, 44)), isTrue);
      expect(EventTimeRules.todayOpen(ist(2026, 12, 2, 21, 45)), isFalse);
      expect(EventTimeRules.picks(ist(2026, 12, 2, 22, 0)), [EventTimeRules.tomorrow, EventTimeRules.weekend]);
      expect(EventTimeRules.firstDay(ist(2026, 12, 2, 22, 0)), DateTime(2026, 12, 3));
      expect(EventTimeRules.picks(ist(2026, 12, 2, 9, 0)), [EventTimeRules.today, EventTimeRules.tomorrow, EventTimeRules.weekend]);
    });

    test('the IST day is used even when the device clock is past midnight UTC', () {
      final now = DateTime.utc(2026, 12, 2, 19, 0);
      expect(EventTimeRules.todayOf(now), DateTime(2026, 12, 3));
    });

    test('quick pick time: the chosen time when valid, else 18:00, else the next full hour + 1', () {
      final morning = ist(2026, 12, 2, 10, 0);
      final today = DateTime(2026, 12, 2);
      expect(EventTimeRules.timeFor(today, morning), 18 * 60);
      expect(EventTimeRules.timeFor(today, morning, chosen: 11 * 60), 11 * 60);
      expect(EventTimeRules.timeFor(today, morning, chosen: 9 * 60), 18 * 60, reason: 'a past time falls back');
      final evening = ist(2026, 12, 2, 19, 20);
      expect(EventTimeRules.timeFor(today, evening), 21 * 60);
      expect(EventTimeRules.timeFor(today.add(const Duration(days: 1)), evening, chosen: 9 * 60), 9 * 60);
    });

    for (var i = 0; i < 7; i++) {
      test('This weekend from weekday ${i + 1} is a Saturday or Sunday, never in the past', () {
        final now = ist(2026, 11, 30, 12, 0).add(Duration(days: i));
        final w = EventTimeRules.thisWeekend(now);
        expect(w.weekday == DateTime.saturday || w.weekday == DateTime.sunday, isTrue);
        expect(w.isBefore(EventTimeRules.firstDay(now)), isFalse);
        expect(EventTimeRules.dayOf(EventTimeRules.tomorrow, now), EventTimeRules.todayOf(now).add(const Duration(days: 1)));
        expect(EventTimeRules.matching(w, now), isNotNull);
      });
    }
  });
}
