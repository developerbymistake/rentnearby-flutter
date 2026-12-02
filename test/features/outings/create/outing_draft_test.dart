import 'package:bakhli/features/outings/create/outing_draft.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const city = OutingCity(key: 210000001, name: 'Nainital', state: 'Uttarakhand');

  group('OutingDraft', () {
    test('a fresh draft has one uuid, Anyone, no visibility, 6 seats for a plan and 20 for an event', () {
      final p = OutingDraft.fresh(OutingKind.plan);
      final e = OutingDraft.fresh(OutingKind.event);
      expect(p.clientTripId, hasLength(36));
      expect(p.clientTripId, isNot(e.clientTripId));
      expect(p.joinGender, JoinGender.anyone);
      expect(p.visibility, isNull);
      expect(p.seats, 6);
      expect(e.seats, 20);
      expect(p.dateMode, OutingDateMode.rough);
      expect(p.months, OutingRules.windowMonthsDefault);
    });

    test('copyWith keeps the clientTripId; store round trip keeps every answer', () {
      final d = OutingDraft.fresh(OutingKind.plan).copyWith(
        step: 4,
        city: city,
        title: 'Nainital trip',
        dateMode: OutingDateMode.exact,
        start: DateTime(2026, 12, 6),
        end: DateTime(2026, 12, 8),
        seats: 9,
        joinGender: JoinGender.men,
        visibility: OutingVisibility.friends,
        about: 'Hello',
        aboutEdited: true,
        usedChips: const ['How you plan to share costs'],
      );
      final back = OutingDraft.fromStore(d.toStore(), OutingKind.plan)!;
      expect(back.clientTripId, d.clientTripId);
      expect(back.step, 4);
      expect(back.city!.key, city.key);
      expect(back.title, 'Nainital trip');
      expect(back.dateMode, OutingDateMode.exact);
      expect(back.start, DateTime(2026, 12, 6));
      expect(back.end, DateTime(2026, 12, 8));
      expect(back.seats, 9);
      expect(back.joinGender, JoinGender.men);
      expect(back.visibility, OutingVisibility.friends);
      expect(back.about, 'Hello');
      expect(back.aboutEdited, isTrue);
      expect(back.usedChips, ['How you plan to share costs']);
    });

    test('a stored draft of the other kind, another version or with no id is ignored', () {
      final d = OutingDraft.fresh(OutingKind.plan);
      expect(OutingDraft.fromStore(d.toStore(), OutingKind.event), isNull);
      expect(OutingDraft.fromStore({...d.toStore(), 'v': 2}, OutingKind.plan), isNull);
      expect(OutingDraft.fromStore({...d.toStore(), 'clientTripId': ''}, OutingKind.plan), isNull);
      expect(OutingDraft.fromStore(null, OutingKind.plan), isNull);
    });

    test('broken numbers fall back to the rules (seats, months, minutes, visibility)', () {
      final j = {...OutingDraft.fresh(OutingKind.event).toStore(), 'seats': 99, 'months': 9, 'eventMinutes': 5000, 'visibility': 'secret'};
      final back = OutingDraft.fromStore(j, OutingKind.event)!;
      expect(back.seats, 20);
      expect(back.months, OutingRules.windowMonthsMax);
      expect(back.eventMinutes, isNull);
      expect(back.visibility, isNull);
    });

    test('the event place keeps its signed ref and expiry', () {
      final p = EventPlaceDraft(
        name: 'Tallital Boat Club',
        detail: 'Mall Road, Nainital',
        spotId: 's1',
        latitude: 29.38,
        longitude: 79.46,
        placeRef: 'ref',
        expiresAt: DateTime.utc(2026, 12, 2, 7),
      );
      final d = OutingDraft.fresh(OutingKind.event).copyWith(place: p);
      final back = OutingDraft.fromStore(d.toStore(), OutingKind.event)!.place!;
      expect(back.placeRef, 'ref');
      expect(back.spotId, 's1');
      expect(back.usableAt(DateTime.utc(2026, 12, 2, 6)), isTrue);
      expect(back.usableAt(DateTime.utc(2026, 12, 2, 6, 59, 30)), isFalse, reason: 'a ref about to expire is resolved again');
      expect(d.copyWith(clearPlace: true).place, isNull);
    });

    test('auto title is "<City> trip" for a plan and empty for an event', () {
      expect(OutingDraft.fresh(OutingKind.plan).copyWith(city: city).autoTitle, 'Nainital trip');
      expect(OutingDraft.fresh(OutingKind.event).copyWith(city: city).autoTitle, '');
    });
  });

  group('auto About (COPY section 2 templates)', () {
    test('plan, exact dates', () {
      final d = OutingDraft.fresh(OutingKind.plan)
          .copyWith(city: city, dateMode: OutingDateMode.exact, start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 8), seats: 6);
      expect(d.autoAbout(), "Going to Nainital, Dec 6 – Dec 8. 6 seats for friends. Open to anyone. Let's share the ride and the costs.");
    });

    test('plan, rough window', () {
      final d = OutingDraft.fresh(OutingKind.plan).copyWith(city: city, months: 2, seats: 3, joinGender: JoinGender.women);
      expect(d.autoAbout(), "Going to Nainital within 2 months. 3 seats for friends. Women only. Let's share the ride and the costs.");
      expect(d.copyWith(months: 1).autoAbout(), contains('within 1 month.'));
    });

    test('event', () {
      final d = OutingDraft.fresh(OutingKind.event).copyWith(
        title: 'Sunday lake clean-up',
        eventDate: DateTime(2026, 12, 7),
        eventMinutes: 18 * 60,
        place: const EventPlaceDraft(name: 'Tallital', latitude: 1, longitude: 2),
        seats: 20,
      );
      expect(d.autoAbout(), 'Sunday lake clean-up on Dec 7 at 6:00 PM, Tallital. 20 places. Open to anyone.');
    });
  });

  group('CreateFormats', () {
    test('day, day-first, range and time', () {
      expect(CreateFormats.day(DateTime(2026, 12, 6)), 'Dec 6');
      expect(CreateFormats.dayFirst(DateTime(2026, 12, 11)), '11 Dec');
      expect(CreateFormats.range(DateTime(2026, 12, 6), DateTime(2026, 12, 8)), 'Dec 6 – Dec 8');
      expect(CreateFormats.range(DateTime(2026, 12, 6), DateTime(2026, 12, 6)), 'Dec 6');
      expect(CreateFormats.time(0), '12:00 AM');
      expect(CreateFormats.time(12 * 60 + 5), '12:05 PM');
      expect(CreateFormats.time(18 * 60), '6:00 PM');
    });
  });
}
