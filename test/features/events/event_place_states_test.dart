import 'package:bakhli/features/events/event_place_search.dart';
import 'package:bakhli/features/events/event_place_step.dart';
import 'package:bakhli/features/events/event_search_strings.dart';
import 'package:bakhli/features/outings/create/outing_create_screen.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/five_sizes.dart';
import '../outings/create/create_test_kit.dart';

Future<void> _search(WidgetTester tester, String q) async {
  await tester.enterText(find.byKey(EventPlaceStep.searchKey), q);
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump();
}

void main() {
  setUp(() {
    Get.reset();
    seedCatalog();
  });
  tearDown(Get.reset);

  testWidgets('FIX-3: every Photon row outside the city: a clear line, not the plain no-result card', (tester) async {
    final r = CreateRig(OutingKind.event,
        search: EventPlaceSearch(
            spots: (_) async => spots,
            photon: (q, _) async => const [EventPlaceCandidate(name: 'Haridwar Railway Station', latitude: 29.946, longitude: 78.153)]));
    await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
    await _search(tester, 'haridwar');
    expect(find.byKey(EventPlaceStep.outsideKey), findsOneWidget);
    expect(find.text(EventSearchStrings.outsideLine), findsOneWidget);
    expect(find.text(OutingStrings.noPlaceTitle), findsNothing);
    expect(find.text('Haridwar Railway Station'), findsNothing);
  });

  testWidgets('FIX-3: after three failures the note says search is paused for a minute', (tester) async {
    final r = CreateRig(OutingKind.event, search: EventPlaceSearch(spots: (_) async => spots, photon: (q, _) async => throw StateError('down')));
    await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
    for (final q in ['mall', 'malla', 'mallb']) {
      await _search(tester, q);
    }
    await _search(tester, 'mallc');
    expect(find.byKey(EventPlaceStep.downKey), findsOneWidget);
    expect(find.textContaining(EventSearchStrings.pausedLine), findsOneWidget);
  });

  testWidgets('FIX-3: two letters already search Photon', (tester) async {
    final asked = <String>[];
    final r = CreateRig(OutingKind.event,
        search: EventPlaceSearch(
            spots: (_) async => spots,
            photon: (q, _) async {
              asked.add(q);
              return const [EventPlaceCandidate(name: 'Snow View Point', latitude: 29.40, longitude: 79.46)];
            }));
    await pumpAtSize(tester, OutingCreateScreen(kind: OutingKind.event, controller: r.controller()), const Size(360, 800));
    await _search(tester, 'sn');
    expect(asked, ['sn']);
    expect(find.text('Snow View Point'), findsOneWidget);
  });
}
