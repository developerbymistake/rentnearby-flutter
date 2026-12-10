import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/page/sections/outing_facts_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/real_phone.dart';
import '../outings/data/fake_outing_transport.dart';

void main() {
  testWidgets('event page: the pin address with its landmark; a tap hands the pin over', (tester) async {
    final page = OutingPage.fromJson({
      ...sample('outing_page_owner.json'),
      'kind': 'event',
      'when': {'mode': 'at', 'eventAt': '2026-12-13T18:00:00+05:30'},
      'meet': {'name': 'Mall Road, Tallital, Nainital', 'detail': 'Nainital district', 'landmark': 'In front of the boat club gate', 'latitude': 29.38, 'longitude': 79.46},
    });
    OutingMeet? tapped;
    await pumpPhone(tester, Scaffold(body: OutingFactsCard(page: page, onMeet: (m) => tapped = m)));
    expect(find.text('Mall Road, Tallital, Nainital'), findsOneWidget);
    expect(find.text('In front of the boat club gate'), findsOneWidget);
    await tester.tap(find.text('Mall Road, Tallital, Nainital'));
    expect(tapped?.landmark, 'In front of the boat club gate');
  });
}
