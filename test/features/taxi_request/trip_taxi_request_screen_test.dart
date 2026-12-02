import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/controllers/trip_taxi_request_controller.dart';
import 'package:bakhli/features/trip/models/taxi_request_models.dart';
import 'package:bakhli/features/trip/screens/trip_taxi_request_screen.dart';
import 'package:bakhli/features/trip/utils/taxi_result.dart';
import 'package:bakhli/features/trip/widgets/taxi_request/taxi_date_rows.dart';
import 'package:bakhli/features/trip/widgets/taxi_request/your_places_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/five_sizes.dart';
import '../../support/keyboard_probe.dart';
import '../../support/real_phone.dart';
import 'taxi_event_request_test.dart' show eventPlaces;
import 'taxi_request_controller_fakes.dart';

const _kathgodam = 6377270;

TripTaxiRequestController taxiController(FakeTaxiRepo repo, {DateTime? now}) {
  var n = 0;
  return TripTaxiRequestController(
    repo: repo,
    enquiries: FakeEnquiries(),
    realtime: null,
    refreshPlan: (_) async => true,
    onLegacyClosed: () {},
    newClientId: () => 'client-${++n}',
    now: () => now ?? DateTime.utc(2026, 12, 10, 6),
  );
}

FakeTaxiRepo eventRepo() => FakeTaxiRepo()..placesAnswer = TaxiOk(eventPlaces());

FakeTaxiRepo caseARepo() => FakeTaxiRepo()..placesAnswer = TaxiOk(TaxiPickupPlaces.fromJson({...sampleJson('pickup_places.json'), 'placesCount': 0}));

const List<String> placeNames = ['Naini Lake', 'Naina Devi Temple', 'Snow View Point', 'Mall Road'];

TripTaxiRequestScreen taxiScreen(TripTaxiRequestController c, {List<String> names = const [], List<TaxiRequest>? sent}) => TripTaxiRequestScreen(
      controller: c,
      tripId: 't1',
      placeNames: names,
      onSent: (r) => sent?.add(r),
      onBack: () {},
    );

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> tapKey(WidgetTester tester, Key key) async {
  final f = find.byKey(key);
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await settle(tester);
}

Future<void> next(WidgetTester tester) => tapKey(tester, FlowCta.nextKey);

String sumRow(WidgetTester tester, String name) => tester.widget<Text>(find.byKey(ValueKey('taxi_sum_$name'))).data!;

bool ctaEnabled(WidgetTester tester) => tester.widget<GradientPillButton>(find.byKey(FlowCta.nextKey)).enabled;

void main() {
  group('plan, case A (14a-14c)', () {
    testWidgets('pickup -> days -> drop -> car with the summary by dates', (tester) async {
      final c = taxiController(caseARepo());
      await pumpAtSize(tester, taxiScreen(c), phoneSize);
      await settle(tester);
      expect(find.text('Do you need a pickup from a hub?'), findsOneWidget);
      expect(find.text('Where drivers meet you on Dec 18'), findsOneWidget);
      expect(ctaEnabled(tester), isFalse, reason: 'pickup on needs a hub');
      await tapKey(tester, const ValueKey('taxi_pickup_$_kathgodam'));
      expect(find.text('Pickup hub, 6 drivers'), findsOneWidget);
      await next(tester);

      expect(find.text('Which days do you need a taxi?'), findsOneWidget);
      expect(find.byType(YourPlacesCard), findsNothing, reason: 'case A: no places card');
      expect(find.byKey(TaxiDateRows.keyOf(DateTime(2026, 12, 18))), findsOneWidget);
      expect(find.text('Friday'), findsOneWidget);
      await tapKey(tester, TaxiDateRows.keyOf(DateTime(2026, 12, 20)));
      await next(tester);

      expect(find.text('Where should the taxi drop you at the end?'), findsOneWidget);
      await next(tester);

      expect(find.text('Choose your car'), findsOneWidget);
      expect(find.text('Set from 2 travellers'), findsOneWidget);
      expect(sumRow(tester, 'pickup'), 'Kathgodam, Dec 18');
      expect(sumRow(tester, 'sightseeing'), 'Dec 18, Dec 19, Dec 21');
      expect(find.byKey(const ValueKey('taxi_sum_places')), findsNothing);
      expect(sumRow(tester, 'drop'), 'Same as pickup, Dec 21');
      expect(sumRow(tester, 'car'), '4 seater');
      expect(find.textContaining(' km'), findsNothing, reason: 'no km anywhere (07 acceptance 1)');
    });

    testWidgets('No sightseeing taxi turns the days off and moves on', (tester) async {
      final c = taxiController(caseARepo());
      await pumpAtSize(tester, taxiScreen(c), phoneSize);
      await settle(tester);
      await tapKey(tester, const ValueKey('taxi_pickup_$_kathgodam'));
      await next(tester);
      await tapKey(tester, TripTaxiRequestScreen.skipSightseeingKey);
      expect(c.form.value!.sightseeingActive, isFalse);
      expect(find.text('Where should the taxi drop you at the end?'), findsOneWidget);
    });

    testWidgets('Request taxi sends the dates body once and hands the request over', (tester) async {
      final repo = caseARepo();
      repo.createAnswers.add(TaxiOk(sampleRequest('taxi_request_finding.json')));
      final sent = <TaxiRequest>[];
      final c = taxiController(repo);
      await pumpAtSize(tester, taxiScreen(c, sent: sent), phoneSize);
      await settle(tester);
      await tapKey(tester, const ValueKey('taxi_pickup_$_kathgodam'));
      await next(tester);
      await next(tester);
      await next(tester);
      await next(tester);
      expect(repo.createBodies.length, 1);
      expect((repo.createBodies.single['sightseeing'] as Map)['dates'], ['2026-12-18', '2026-12-19', '2026-12-20', '2026-12-21']);
      expect(repo.createBodies.single['sharePlaces'], isFalse);
      expect(sent.length, 1);
    });
  });

  group('plan, case B (14d, 14e)', () {
    testWidgets('Your places card with the switch; Places row in the summary; off removes it', (tester) async {
      final c = taxiController(FakeTaxiRepo());
      await pumpAtSize(tester, taxiScreen(c, names: placeNames), phoneSize);
      await settle(tester);
      await tapKey(tester, const ValueKey('taxi_pickup_$_kathgodam'));
      await next(tester);
      expect(find.text('Your places (4)'), findsOneWidget);
      expect(find.text('Shared with the driver so he knows the plan.'), findsOneWidget);
      await next(tester);
      await next(tester);
      expect(sumRow(tester, 'places'), '4 shared with driver');
      await tapKey(tester, FlowHeader.backKey);
      await tapKey(tester, FlowHeader.backKey);
      await tapKey(tester, YourPlacesCard.switchKey);
      await next(tester);
      await next(tester);
      expect(find.byKey(const ValueKey('taxi_sum_places')), findsNothing);
    });
  });

  group('event (E12, E13)', () {
    testWidgets('two steps: pickup then car; drop is the event place with date and time', (tester) async {
      final c = taxiController(eventRepo(), now: DateTime.utc(2026, 12, 6, 6));
      await pumpAtSize(tester, taxiScreen(c), phoneSize);
      await settle(tester);
      expect(find.text('Do you need a pickup?'), findsOneWidget);
      expect(find.textContaining('Taxi will take you to Tallital Boat Club on Dec 7 at'), findsOneWidget);
      expect(find.text('You reach the pickup yourself'), findsOneWidget);
      await tapKey(tester, const ValueKey('taxi_pickup_$_kathgodam'));
      await next(tester);
      expect(find.text('Choose your car'), findsOneWidget);
      expect(sumRow(tester, 'drop'), 'Tallital Boat Club (event)');
      expect(find.byKey(const ValueKey('taxi_sum_when')), findsOneWidget);
      expect(find.byKey(const ValueKey('taxi_sum_sightseeing')), findsNothing);
      final bar = tester.widget<FlowStepBar>(find.byType(FlowStepBar));
      expect(bar.count, 2);
    });
  });

  group('states', () {
    testWidgets('no pickup hub: one calm line and No, I will reach', (tester) async {
      final repo = FakeTaxiRepo()..placesAnswer = TaxiOk(TaxiPickupPlaces.fromJson({...sampleJson('pickup_places.json'), 'pickup': <Object>[]}));
      final c = taxiController(repo);
      await pumpAtSize(tester, taxiScreen(c), phoneSize);
      await settle(tester);
      expect(find.byKey(const ValueKey('taxi_pickup_empty')), findsOneWidget);
      await tapKey(tester, const ValueKey('taxi_pickup_skip'));
      expect(c.form.value!.pickupOn, isFalse);
    });

    testWidgets('load failure shows retry; paused shows the note', (tester) async {
      final repo = FakeTaxiRepo()..placesAnswer = const TaxiOffline<TaxiPickupPlaces>();
      final c = taxiController(repo);
      await pumpAtSize(tester, taxiScreen(c), phoneSize);
      await settle(tester);
      expect(find.byKey(TripTaxiRequestScreen.retryKey), findsOneWidget);
      repo.placesAnswer = TaxiOk(TaxiPickupPlaces.fromJson({...sampleJson('pickup_places.json'), 'paused': true}));
      await c.loadPlaces('t1');
      await settle(tester);
      expect(find.byKey(const ValueKey('taxi_request_paused')), findsOneWidget);
    });
  });

  group('responsive and keyboard (RC-18..RC-20)', () {
    testSevenSizes('pickup step', () => taxiScreen(taxiController(FakeTaxiRepo()), names: placeNames), check: (tester, size, scale) async {
      await settle(tester);
      expect(find.byKey(FlowCta.nextKey), findsOneWidget);
    });

    testSevenSizes('car step with the summary', () => taxiScreen(taxiController(FakeTaxiRepo()), names: placeNames), check: (tester, size, scale) async {
      await settle(tester);
      await tapKey(tester, const ValueKey('taxi_pickup_$_kathgodam'));
      await next(tester);
      await next(tester);
      await next(tester);
      expect(find.byKey(TripTaxiRequestScreen.summaryKey), findsOneWidget);
    });

    testWidgets('a keyboard inset never moves the header and keeps the CTA above it', (tester) async {
      await pumpAtSize(tester, taxiScreen(taxiController(FakeTaxiRepo())), const Size(360, 800));
      await settle(tester);
      await probeKeyboard(tester, header: find.byType(FlowHeader), cta: find.byKey(FlowCta.nextKey));
    });
  });
}
