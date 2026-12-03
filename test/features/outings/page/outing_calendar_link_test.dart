import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/page/sections/outing_facts_card.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outing_page_test_kit.dart';

void main() {
  Outing of(Map<String, dynamic> when) => Outing.parse(pageJson('outing_page_visitor.json', {'when': when}));

  test('exact dates become an all-day calendar entry that includes the last day', () {
    final uri = OutingCalendarLink.uriOf(of({'mode': 'exact', 'startDate': '2030-12-30', 'endDate': '2030-12-31'}), 'Nainital')!;
    expect(uri.queryParameters['dates'], '20301230/20310101');
    expect(uri.queryParameters['location'], 'Nainital');
  });

  test('an event time becomes a two hour UTC entry', () {
    final uri = OutingCalendarLink.uriOf(of({'mode': 'at', 'eventAt': '2030-12-07T12:30:00Z'}), 'Boat Club')!;
    expect(uri.queryParameters['dates'], '20301207T123000Z/20301207T143000Z');
  });

  test('a rough window has no calendar link', () {
    expect(OutingCalendarLink.uriOf(of({'mode': 'rough', 'months': 2}), 'Nainital'), isNull);
  });
}
