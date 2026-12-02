import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/trip/utils/trip_enquiry_rules.dart';
import 'package:flutter_test/flutter_test.dart';

// The same file is read by the Backend StayEnquiryTextContractTests (07 D13, R6): app preview == server text.
void main() {
  final json = jsonDecode(File('test/contract_samples/stay_enquiry_text.json').readAsStringSync()) as Map<String, dynamic>;
  final cases = (json['cases'] as List).cast<Map<String, dynamic>>();

  test('the sample file has the 4 cases (no places, places, 1 adult, more than 8 places)', () {
    expect(cases.length, 4);
  });

  for (final c in cases) {
    test('stayPreview == server text: ${c['text']}', () {
      final text = TripEnquiryRules.stayPreview(
        city: c['city'] as String,
        checkIn: DateTime.parse(c['checkIn'] as String),
        checkOut: DateTime.parse(c['checkOut'] as String),
        adults: c['adults'] as int,
        children: c['children'] as int,
        places: (c['places'] as List).cast<String>(),
      );
      expect(text, c['text']);
    });
  }

  test('the 14h and 14j lines of the mock', () {
    expect(
      TripEnquiryRules.stayPreview(city: 'Nainital', checkIn: DateTime(2026, 12, 6), checkOut: DateTime(2026, 12, 8), adults: 2, children: 1),
      'We are 2 adults and 1 child. Check-in Dec 6, check-out Dec 8 (2 nights) in Nainital.',
    );
    expect(
      TripEnquiryRules.stayPreview(
          city: 'Nainital', checkIn: DateTime(2026, 12, 6), checkOut: DateTime(2026, 12, 8), adults: 2, children: 1, places: const ['Naini Lake', 'Snow View Point']),
      endsWith('Places we plan to visit: Naini Lake, Snow View Point.'),
    );
  });
}
