import 'package:bakhli/features/trip/controllers/trip_supply_controller.dart';
import 'package:flutter_test/flutter_test.dart';

// 07 D11 / 3.5: the stay window is the plan's dates from today; the list query carries guests, nights and check-in.
void main() {
  final dec6 = DateTime(2026, 12, 6);
  final dec8 = DateTime(2026, 12, 8);

  group('the stay window by dates', () {
    test('before the trip: arrival to leaving day', () {
      final w = StayWindow.of(dec6, dec8, DateTime(2026, 12, 1))!;
      expect(w.checkIn, dec6);
      expect(w.checkOut, dec8);
      expect(w.nights, 2);
      expect(w.nightDates, [dec6, DateTime(2026, 12, 7)]);
    });

    test('during the trip: past nights are trimmed', () {
      final w = StayWindow.of(dec6, dec8, DateTime(2026, 12, 7))!;
      expect(w.checkIn, DateTime(2026, 12, 7));
      expect(w.nights, 1);
    });

    test('on the leaving day there is no night left; no dates no window', () {
      expect(StayWindow.of(dec6, dec8, dec8)!.isEmpty, isTrue);
      expect(StayWindow.of(null, dec8, dec6), isNull);
    });
  });

  test('party params: guests = adults + children, nights and check-in of the window', () {
    final w = StayWindow.of(dec6, dec8, DateTime(2026, 12, 1));
    expect(TripSupplyController.partyParams(guests: 3, window: w), {'guests': 3, 'nights': 2, 'checkIn': '2026-12-06'});
    expect(TripSupplyController.partyParams(guests: 0, window: null), {'guests': 1});
  });
}
