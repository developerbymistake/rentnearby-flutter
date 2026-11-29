import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/trip/controllers/trip_taxi_request_controller.dart';
import 'package:bakhli/features/trip/models/taxi_request_models.dart';
import 'package:bakhli/features/trip/screens/trip_taxi_request_screen.dart';
import 'package:bakhli/features/trip/utils/taxi_result.dart';
import 'package:bakhli/features/trip/widgets/taxi_request/taxi_day_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/five_sizes.dart';
import '../../support/real_phone.dart';
import 'taxi_request_controller_fakes.dart';

const _oldAskId = 'c7d1e2f3-4a5b-4c6d-8e9f-0a1b2c3d4e5f';

const _cities = ['Nainital', 'Nainital', 'Nainital', 'Ranikhet', 'Kausani', 'Almora', 'Almora', 'Jim Corbett', 'Jim Corbett'];

final List<TaxiRequestDayRow> _rows = [
  for (var i = 0; i < _cities.length; i++)
    TaxiRequestDayRow(
      day: i + 1,
      leg: _cities.indexOf(_cities[i]) + 1,
      city: _cities[i],
      places: ['Spot ${i + 1}a', 'Spot ${i + 1}b'],
      km: 20 + i,
    ),
];

class _CountingRepo extends FakeTaxiRepo {
  int placeCalls = 0;

  @override
  Future<TaxiResult<TaxiPickupPlaces>> pickupPlaces(String tripId) {
    placeCalls++;
    return super.pickupPlaces(tripId);
  }
}

TaxiPickupPlaces _emptyPickup() => TaxiPickupPlaces.fromJson({
      ...sampleJson('pickup_places.json'),
      'firstCity': {'cityKey': 1, 'name': 'Mukteshwar'},
      'pickup': <Object>[],
    });

TripTaxiRequestController _controller(FakeTaxiRepo repo, {FakeEnquiries? enquiries}) {
  var n = 0;
  return TripTaxiRequestController(
    repo: repo,
    enquiries: enquiries ?? FakeEnquiries(),
    realtime: null,
    refreshPlan: (_) async => true,
    onLegacyClosed: () {},
    newClientId: () => 'client-${++n}',
  );
}

class _Sent {
  final List<TaxiRequest> requests = [];
}

TripTaxiRequestScreen _screen(TripTaxiRequestController c, {_Sent? sent, VoidCallback? onTryAnotherCity, VoidCallback? onBack}) => TripTaxiRequestScreen(
      controller: c,
      tripId: 't1',
      rows: _rows,
      onSent: (r) => (sent ?? _Sent()).requests.add(r),
      onTryAnotherCity: onTryAnotherCity ?? () {},
      onBack: onBack ?? () {},
    );

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _pump(WidgetTester tester, TripTaxiRequestController c, {_Sent? sent, Size size = phoneSize, VoidCallback? onTryAnotherCity, VoidCallback? onBack}) async {
  await pumpAtSize(tester, _screen(c, sent: sent, onTryAnotherCity: onTryAnotherCity, onBack: onBack), size);
  await _settle(tester);
}

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await _settle(tester);
}

Future<void> _tapKey(WidgetTester tester, String key) => _tap(tester, find.byKey(ValueKey(key)));

Future<void> _offDays(WidgetTester tester, List<int> days) async {
  for (final d in days) {
    await _tapKey(tester, 'taxi_day_switch_$d');
  }
}

const _allDays = [1, 2, 3, 4, 5, 6, 7, 8, 9];

Future<void> _pickKathgodam(WidgetTester tester) => _tapKey(tester, 'taxi_pickup_6377270');

Future<void> _next(WidgetTester tester) => _tapKey(tester, 'taxi_step_next');

Future<void> _nextTimes(WidgetTester tester, int n) async {
  for (var i = 0; i < n; i++) {
    await _next(tester);
  }
}

Future<void> _toCar(WidgetTester tester) async {
  await _pickKathgodam(tester);
  await _nextTimes(tester, 3);
}

String? _hint(WidgetTester tester) {
  final f = find.byKey(const ValueKey('taxi_request_summary'));
  return f.evaluate().isEmpty ? null : tester.widget<Text>(f).data;
}

String _row(WidgetTester tester, String name) => tester.widget<Text>(find.byKey(ValueKey('taxi_sum_$name'))).data!;

bool _enabled(WidgetTester tester, String key) => tester.widget<GradientPillButton>(find.byKey(ValueKey(key))).enabled;

bool _sendEnabled(WidgetTester tester) => _enabled(tester, 'taxi_request_send');

bool _nextEnabled(WidgetTester tester) => _enabled(tester, 'taxi_step_next');

Future<TripTaxiRequestController> _ready(WidgetTester tester, {FakeTaxiRepo? repo, _Sent? sent}) async {
  final c = _controller(repo ?? FakeTaxiRepo());
  await _pump(tester, c, sent: sent);
  return c;
}

void main() {
  testWidgets('frame_21_steps_all_on', (tester) async {
    final c = await _ready(tester);
    expect(find.text('Request taxi'), findsOneWidget);
    expect(find.text('Step 1 of 4 · Pickup'), findsOneWidget);
    expect(find.byKey(const ValueKey('taxi_step_dots')), findsOneWidget);
    expect(find.text('Do you need a pickup from a hub?'), findsOneWidget);
    expect(find.text('Yes, pick me up'), findsOneWidget);
    expect(find.text('No, I will reach'), findsOneWidget);
    expect(find.text('CHOOSE PICKUP'), findsOneWidget);
    expect(find.text('Kathgodam'), findsOneWidget);
    expect(find.text('6 drivers'), findsOneWidget);
    expect(find.text('Haldwani'), findsOneWidget);
    expect(find.text('9 drivers'), findsOneWidget);
    expect(find.byKey(const ValueKey('taxi_step_back')), findsNothing);
    expect(_hint(tester), 'Choose a pickup');
    expect(_nextEnabled(tester), isFalse);
    await _pickKathgodam(tester);
    expect(_hint(tester), isNull);
    expect(_nextEnabled(tester), isTrue);

    await _next(tester);
    expect(find.text('Step 2 of 4 · Sightseeing'), findsOneWidget);
    expect(find.text('Which days do you need a taxi for sightseeing?'), findsOneWidget);
    expect(find.text('3 days'), findsOneWidget);
    expect(find.text('Day 1 · Nainital'), findsOneWidget);
    expect(find.text('About 20 km'), findsNothing);
    expect(find.textContaining(' km'), findsNothing);
    expect(_hint(tester), '9 sightseeing days');
    await _offDays(tester, [3, 7, 9]);
    expect(_hint(tester), '6 sightseeing days');
    expect(find.byKey(const ValueKey('taxi_step_back')), findsOneWidget);

    await _next(tester);
    expect(find.text('Step 3 of 4 · Drop'), findsOneWidget);
    expect(find.text('Where should the taxi drop you at the end?'), findsOneWidget);
    expect(find.text('Yes, drop me'), findsOneWidget);
    expect(find.text('Same as pickup'), findsOneWidget);
    expect(find.text('Choose another place'), findsOneWidget);
    expect(find.text('CHOOSE DROP'), findsNothing);
    expect(_nextEnabled(tester), isTrue);

    await _next(tester);
    expect(find.text('Step 4 of 4 · Your car'), findsOneWidget);
    expect(find.text('Choose your car'), findsOneWidget);
    expect(find.text('Set from 2 travellers'), findsOneWidget);
    expect(find.text('4 seater'), findsWidgets);
    expect(find.text('6 seater'), findsOneWidget);
    expect(find.text('7 seater'), findsOneWidget);
    expect(find.text('12 seater'), findsOneWidget);
    expect(_row(tester, 'pickup'), 'Kathgodam');
    expect(_row(tester, 'sightseeing'), '6 days');
    expect(_row(tester, 'drop'), 'Same as pickup');
    expect(_row(tester, 'car'), '4 seater');
    expect(find.byKey(const ValueKey('taxi_step_next')), findsNothing);
    expect(_hint(tester), isNull);
    expect(_sendEnabled(tester), isTrue);
    expect(c.form.value!.summary, 'Pickup at Kathgodam, 6 sightseeing days, drop same as pickup');
  });

  testWidgets('frame_22_all_off_disables_send', (tester) async {
    await _ready(tester);
    await _tapKey(tester, 'taxi_pickup_no');
    expect(find.text('CHOOSE PICKUP'), findsNothing);
    expect(_nextEnabled(tester), isTrue);
    await _next(tester);
    await _offDays(tester, _allDays);
    expect(_hint(tester), 'No sightseeing taxi');
    expect(_nextEnabled(tester), isTrue);
    await _next(tester);
    await _tapKey(tester, 'taxi_drop_no');
    expect(find.text('Same as pickup'), findsNothing);
    await _next(tester);
    expect(_hint(tester), 'Turn on at least one section');
    expect(_sendEnabled(tester), isFalse);
    expect(_row(tester, 'pickup'), 'Not needed');
    expect(_row(tester, 'sightseeing'), 'Not needed');
    expect(_row(tester, 'drop'), 'Not needed');
  });

  testWidgets('frame_23_pickup_only', (tester) async {
    final c = await _ready(tester);
    await _pickKathgodam(tester);
    await _next(tester);
    await _offDays(tester, _allDays);
    await _next(tester);
    await _tapKey(tester, 'taxi_drop_no');
    await _next(tester);
    expect(c.form.value!.summary, 'Pickup at Kathgodam');
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('frame_24_sightseeing_only', (tester) async {
    final c = await _ready(tester);
    await _tapKey(tester, 'taxi_pickup_no');
    await _next(tester);
    await _offDays(tester, [3, 7, 9]);
    await _next(tester);
    await _tapKey(tester, 'taxi_drop_no');
    await _next(tester);
    expect(c.form.value!.summary, '6 sightseeing days');
    expect(_row(tester, 'sightseeing'), '6 days');
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('frame_25_drop_only_shows_the_list_without_same_as_pickup', (tester) async {
    final c = await _ready(tester);
    await _tapKey(tester, 'taxi_pickup_no');
    await _next(tester);
    await _offDays(tester, _allDays);
    await _next(tester);
    expect(find.text('Same as pickup'), findsNothing);
    expect(find.text('Choose another place'), findsNothing);
    expect(find.text('CHOOSE DROP'), findsOneWidget);
    expect(find.text('Ramnagar'), findsOneWidget);
    expect(find.text('5 drivers'), findsOneWidget);
    expect(_hint(tester), 'Choose a drop');
    expect(_nextEnabled(tester), isFalse);
    await _tapKey(tester, 'taxi_drop_2738820');
    expect(_nextEnabled(tester), isTrue);
    await _next(tester);
    expect(c.form.value!.summary, 'Drop at Ramnagar');
    expect(_row(tester, 'drop'), 'Ramnagar');
    expect(_sendEnabled(tester), isTrue);
  });

  testWidgets('frame_26_choose_another_drop_keeps_next_off_until_picked', (tester) async {
    final c = await _ready(tester);
    await _pickKathgodam(tester);
    await _nextTimes(tester, 2);
    expect(c.form.value!.summary, 'Pickup at Kathgodam, 9 sightseeing days, drop same as pickup');
    await _tapKey(tester, 'taxi_drop_other');
    expect(find.text('CHOOSE DROP'), findsOneWidget);
    expect(find.text('Ramnagar'), findsOneWidget);
    expect(find.text('Kashipur'), findsOneWidget);
    expect(_hint(tester), 'Choose a drop');
    expect(_nextEnabled(tester), isFalse);
    await _tapKey(tester, 'taxi_drop_1525290');
    expect(_nextEnabled(tester), isTrue);
    expect(c.form.value!.summary, 'Pickup at Kathgodam, 9 sightseeing days, drop at Kashipur');
    await _tapKey(tester, 'taxi_drop_same');
    expect(c.form.value!.summary, 'Pickup at Kathgodam, 9 sightseeing days, drop same as pickup');
    expect(find.text('Ramnagar'), findsNothing);
    expect(_nextEnabled(tester), isTrue);
  });

  testWidgets('frame_28_empty_pickup_list', (tester) async {
    var tried = 0;
    final repo = FakeTaxiRepo()..placesAnswer = TaxiOk(_emptyPickup());
    final c = _controller(repo);
    await _pump(tester, c, onTryAnotherCity: () => tried++);
    expect(find.text('No taxi drivers registered near here yet'), findsOneWidget);
    expect(find.text('Pickup is not available for Mukteshwar right now.'), findsOneWidget);
    expect(find.text('Skip taxi'), findsOneWidget);
    expect(find.text('Try another city'), findsOneWidget);
    expect(find.text('Kathgodam'), findsNothing);
    expect(find.text('Haldwani'), findsNothing);
    expect(_hint(tester), 'No pickup available here');
    expect(_nextEnabled(tester), isFalse);
    await _tapKey(tester, 'taxi_pickup_try_another');
    expect(tried, 1);
    await _tapKey(tester, 'taxi_pickup_skip');
    expect(c.form.value!.pickupOn, isFalse);
    expect(find.text('No taxi drivers registered near here yet'), findsNothing);
    expect(_nextEnabled(tester), isTrue);
  });

  testWidgets('empty pickup list shows no fallback list with every section on', (tester) async {
    final repo = FakeTaxiRepo()..placesAnswer = TaxiOk(_emptyPickup());
    final c = _controller(repo);
    await _pump(tester, c);
    expect(c.form.value!.summary, 'No pickup available here');
    expect(find.text('No taxi drivers registered near here yet'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+ drivers?$')), findsNothing);
    expect(_nextEnabled(tester), isFalse);
  });

  testWidgets('day toggle changes the step line', (tester) async {
    await _ready(tester);
    await _pickKathgodam(tester);
    await _next(tester);
    expect(_hint(tester), '9 sightseeing days');
    await _tapKey(tester, 'taxi_day_switch_2');
    expect(_hint(tester), '8 sightseeing days');
    await _tapKey(tester, 'taxi_day_switch_2');
    expect(_hint(tester), '9 sightseeing days');
  });

  testWidgets('back button and system back go to the previous step, then leave', (tester) async {
    var left = 0;
    final c = _controller(FakeTaxiRepo());
    await _pump(tester, c, onBack: () => left++);
    await _toCar(tester);
    expect(find.text('Step 4 of 4 · Your car'), findsOneWidget);
    await _tapKey(tester, 'taxi_step_back');
    expect(find.text('Step 3 of 4 · Drop'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text('Step 2 of 4 · Sightseeing'), findsOneWidget);
    await _tap(tester, find.text('‹'));
    expect(find.text('Step 1 of 4 · Pickup'), findsOneWidget);
    expect(left, 0);
    expect(c.form.value!.pickupCityKey, 6377270);
    await _tap(tester, find.text('‹'));
    expect(left, 1);
  });

  testWidgets('paused banner shows on every step and disables send', (tester) async {
    final repo = FakeTaxiRepo()..placesAnswer = TaxiOk(TaxiPickupPlaces.fromJson({...sampleJson('pickup_places.json'), 'paused': true}));
    await _pump(tester, _controller(repo));
    expect(find.text('Requests are paused right now'), findsOneWidget);
    await _toCar(tester);
    expect(find.text('Requests are paused right now'), findsOneWidget);
    expect(_sendEnabled(tester), isFalse);
  });

  testWidgets('Send calls the controller once', (tester) async {
    final repo = FakeTaxiRepo()..createAnswers.add(TaxiOk(sampleRequest('taxi_request_finding.json')));
    final sent = _Sent();
    await _ready(tester, repo: repo, sent: sent);
    await _toCar(tester);
    await _tapKey(tester, 'taxi_request_send');
    expect(repo.createBodies, hasLength(1));
    expect(repo.createBodies.single['pickup'], {'on': true, 'cityKey': 6377270});
    expect(sent.requests, hasLength(1));
  });

  testWidgets('an off section is not sent', (tester) async {
    final repo = FakeTaxiRepo()..createAnswers.add(TaxiOk(sampleRequest('taxi_request_finding.json')));
    await _ready(tester, repo: repo);
    await _tapKey(tester, 'taxi_pickup_no');
    await _next(tester);
    await _offDays(tester, _allDays);
    await _next(tester);
    await _tapKey(tester, 'taxi_drop_2738820');
    await _next(tester);
    await _tapKey(tester, 'taxi_request_send');
    final body = repo.createBodies.single;
    expect(body['pickup'], {'on': false, 'cityKey': null});
    expect(body['sightseeing'], {'on': false, 'days': <int>[]});
    expect(body['drop'], {'on': true, 'sameAsPickup': false, 'cityKey': 2738820});
  });

  testWidgets('PickupNotAvailable reloads the list and goes back to the pickup step', (tester) async {
    final repo = _CountingRepo()
      ..createAnswers.add(const TaxiRefused(type: 'PickupNotAvailable', statusCode: 409, message: 'Pickup changed'));
    final sent = _Sent();
    final c = await _ready(tester, repo: repo, sent: sent);
    expect(repo.placeCalls, 1);
    await _toCar(tester);
    repo.placesAnswer = TaxiOk(TaxiPickupPlaces.fromJson({
      ...sampleJson('pickup_places.json'),
      'pickup': [
        {'cityKey': 2552100, 'name': 'Haldwani', 'drivers': 9},
      ],
    }));
    await _tapKey(tester, 'taxi_request_send');
    expect(repo.placeCalls, 2);
    expect(sent.requests, isEmpty);
    expect(c.places.value!.pickup.map((p) => p.name), ['Haldwani']);
    expect(find.text('Step 1 of 4 · Pickup'), findsOneWidget);
    expect(find.text('Kathgodam'), findsNothing);
    expect(c.form.value!.summary, startsWith('Choose a pickup'));
    expect(_hint(tester), 'Choose a pickup');
    expect(_nextEnabled(tester), isFalse);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('DropNotAvailable reloads the list and goes back to the drop step', (tester) async {
    final repo = _CountingRepo()
      ..createAnswers.add(const TaxiRefused(type: 'DropNotAvailable', statusCode: 409, message: 'Drop changed'));
    final c = await _ready(tester, repo: repo);
    await _pickKathgodam(tester);
    await _nextTimes(tester, 2);
    await _tapKey(tester, 'taxi_drop_other');
    await _tapKey(tester, 'taxi_drop_1525290');
    await _next(tester);
    repo.placesAnswer = TaxiOk(TaxiPickupPlaces.fromJson({
      ...sampleJson('pickup_places.json'),
      'drop': [
        {'cityKey': 2738820, 'name': 'Ramnagar', 'drivers': 5},
      ],
    }));
    await _tapKey(tester, 'taxi_request_send');
    expect(repo.placeCalls, 2);
    expect(find.text('Step 3 of 4 · Drop'), findsOneWidget);
    expect(find.text('Kashipur'), findsNothing);
    expect(find.text('Ramnagar'), findsOneWidget);
    expect(c.form.value!.dropPlace, isNull);
    expect(_hint(tester), 'Choose a drop');
    expect(_nextEnabled(tester), isFalse);
    await tester.pump(const Duration(seconds: 5));
  });

  group('legacy ask dialog', () {
    TaxiLegacyActive<TaxiRequest> legacy() => const TaxiLegacyActive(rows: [TaxiLegacyRow(id: _oldAskId, booked: false)]);

    testWidgets('legacy_taxi_dialog_cancels_then_sends_again', (tester) async {
      final repo = FakeTaxiRepo()..createAnswers.addAll([legacy(), TaxiOk(sampleRequest('taxi_request_finding.json'))]);
      final enquiries = FakeEnquiries();
      final c = _controller(repo, enquiries: enquiries);
      final sent = _Sent();
      await _pump(tester, c, sent: sent);
      await _toCar(tester);
      await _tapKey(tester, 'taxi_request_send');
      expect(find.text('Taxi already asked'), findsOneWidget);
      expect(find.text('This trip has a taxi ask from an older app version. Cancel it to send a new request.'), findsOneWidget);
      expect(find.text('Keep it'), findsOneWidget);
      expect(find.text('Cancel old ask'), findsOneWidget);
      expect(repo.createBodies, hasLength(1));
      await _tapKey(tester, 'taxi_legacy_cancel');
      expect(enquiries.withdrawn, [_oldAskId]);
      expect(repo.createBodies, hasLength(2));
      expect(sent.requests, hasLength(1));
      expect(find.text('Taxi already asked'), findsNothing);
    });

    testWidgets('legacy_taxi_dialog_keep_changes_nothing', (tester) async {
      final repo = FakeTaxiRepo()..createAnswers.add(legacy());
      final enquiries = FakeEnquiries();
      final c = _controller(repo, enquiries: enquiries);
      final sent = _Sent();
      await _pump(tester, c, sent: sent);
      await _toCar(tester);
      final before = c.form.value!.summary;
      await _tapKey(tester, 'taxi_request_send');
      await _tapKey(tester, 'taxi_legacy_keep');
      expect(find.text('Taxi already asked'), findsNothing);
      expect(enquiries.withdrawn, isEmpty);
      expect(enquiries.cancelled, isEmpty);
      expect(repo.createBodies, hasLength(1));
      expect(sent.requests, isEmpty);
      expect(c.form.value!.summary, before);
      expect(find.text('Step 4 of 4 · Your car'), findsOneWidget);
      expect(_sendEnabled(tester), isTrue);
    });

    testWidgets('legacy_taxi_dialog_five_sizes', (tester) async {
      for (final size in fiveSizes) {
        final repo = FakeTaxiRepo()..createAnswers.add(legacy());
        final c = _controller(repo);
        await _pump(tester, c, size: size);
        await _toCar(tester);
        await _tapKey(tester, 'taxi_request_send');
        expect(find.text('Taxi already asked'), findsOneWidget, reason: sizeLabel(size));
        expect(tester.takeException(), isNull, reason: sizeLabel(size));
        await _tapKey(tester, 'taxi_legacy_keep');
        expect(tester.takeException(), isNull, reason: sizeLabel(size));
      }
    });
  });

  group('seats and overlap', () {
    TripTaxiRequestController withTravellers(FakeTaxiRepo repo, int n) {
      repo.placesAnswer = TaxiOk(TaxiPickupPlaces.fromJson({...sampleJson('pickup_places.json'), 'travellers': n, 'suggestedSeats': 4}));
      return _controller(repo);
    }

    bool seatOn(WidgetTester tester, int s) =>
        tester.widget<Opacity>(find.ancestor(of: find.byKey(ValueKey('taxi_seat_$s')), matching: find.byType(Opacity)).first).opacity == 1;

    bool seatSelected(WidgetTester tester, int s) =>
        tester.widget<Tap3D>(find.ancestor(of: find.byKey(ValueKey('taxi_seat_$s')), matching: find.byType(Tap3D)).first).selected == true;

    testWidgets('car step starts with the seat size from the form rules', (tester) async {
      final c = withTravellers(FakeTaxiRepo(), 5);
      await _pump(tester, c);
      await _toCar(tester);
      expect(c.form.value!.seats, 6);
      expect(seatSelected(tester, 6), isTrue);
      expect(seatSelected(tester, 4), isFalse);
      expect(_row(tester, 'car'), '6 seater');
    });

    testWidgets('six travellers disable the 4 seater', (tester) async {
      final repo = FakeTaxiRepo();
      final c = withTravellers(repo, 6);
      await _pump(tester, c);
      await _toCar(tester);
      expect(seatOn(tester, 4), isFalse);
      expect(seatOn(tester, 6), isTrue);
      expect(c.form.value!.seats, 6);
      await _tapKey(tester, 'taxi_seat_4');
      expect(c.form.value!.seats, 6);
      await _tapKey(tester, 'taxi_seat_12');
      expect(c.form.value!.seats, 12);
      expect(seatSelected(tester, 12), isTrue);
      expect(_row(tester, 'car'), '12 seater');
    });

    testWidgets('above 12 travellers send stays off with the group line', (tester) async {
      final c = withTravellers(FakeTaxiRepo(), 13);
      await _pump(tester, c);
      await _toCar(tester);
      expect(_sendEnabled(tester), isFalse);
      expect(_hint(tester), 'For groups above 12, please send separate requests.');
    });

    testWidgets('overlap error names the other trip and keeps the form', (tester) async {
      final repo = FakeTaxiRepo()
        ..createAnswers.add(const TaxiOverlap(tripId: 't9', tripName: 'Goa Trip', message: 'x'));
      final sent = _Sent();
      await _ready(tester, repo: repo, sent: sent);
      await _toCar(tester);
      await _tapKey(tester, 'taxi_request_send');
      expect(find.text('You already have a taxi request for these dates in Goa Trip.'), findsOneWidget);
      expect(sent.requests, isEmpty);
      expect(_sendEnabled(tester), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('overlap error without a trip name says another trip', (tester) async {
      final repo = FakeTaxiRepo()..createAnswers.add(const TaxiOverlap(tripId: 't9', tripName: '  ', message: 'x'));
      final sent = _Sent();
      await _ready(tester, repo: repo, sent: sent);
      await _toCar(tester);
      await _tapKey(tester, 'taxi_request_send');
      expect(find.text('You already have a taxi request for these dates in another trip.'), findsOneWidget);
      expect(sent.requests, isEmpty);
      expect(_sendEnabled(tester), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('NoReadyDriver on send says no driver is ready and keeps the form', (tester) async {
      final repo = FakeTaxiRepo()..createAnswers.add(const TaxiNoReadyDriver(message: 'server text'));
      final sent = _Sent();
      await _ready(tester, repo: repo, sent: sent);
      await _toCar(tester);
      await _tapKey(tester, 'taxi_request_send');
      expect(find.text('No driver is ready for this route right now. Please try again in a little while.'), findsOneWidget);
      expect(find.textContaining('busy'), findsNothing);
      expect(sent.requests, isEmpty);
      expect(_sendEnabled(tester), isTrue);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('AllDriversBusy on send says all drivers are busy', (tester) async {
      final repo = FakeTaxiRepo()..createAnswers.add(const TaxiAllDriversBusy(message: 'server text'));
      await _ready(tester, repo: repo);
      await _toCar(tester);
      await _tapKey(tester, 'taxi_request_send');
      expect(find.text('All drivers are busy right now. Please try again in a little while.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('header menu Try another city calls back once and keeps the form', (tester) async {
      var tried = 0;
      final c = _controller(FakeTaxiRepo());
      await _pump(tester, c, onTryAnotherCity: () => tried++);
      await _pickKathgodam(tester);
      final before = c.form.value!.summary;
      await _tapKey(tester, 'taxi_request_menu');
      expect(find.text('Try another city'), findsOneWidget);
      await _tap(tester, find.text('Try another city'));
      expect(tried, 1);
      expect(find.text('Try another city'), findsNothing);
      expect(c.form.value!.summary, before);
      expect(find.text('Step 1 of 4 · Pickup'), findsOneWidget);
      expect(_nextEnabled(tester), isTrue);
    });

    testWidgets('SeatsTooFew shows the message and reloads places', (tester) async {
      final repo = _CountingRepo()..createAnswers.add(const TaxiRefused(type: 'SeatsTooFew', statusCode: 400, message: 'm'));
      await _ready(tester, repo: repo);
      await _toCar(tester);
      await _tapKey(tester, 'taxi_request_send');
      expect(repo.placeCalls, 2);
      expect(find.text('Choose a taxi with a seat for everyone.'), findsOneWidget);
      expect(find.text('Step 4 of 4 · Your car'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('seat states at five sizes', (tester) async {
      for (final n in [2, 6, 7, 12, 13]) {
        for (final size in fiveSizes) {
          final c = withTravellers(FakeTaxiRepo(), n);
          await _pump(tester, c, size: size);
          await _toCar(tester);
          await tester.drag(find.byKey(const ValueKey('taxi_step_car')), const Offset(0, -4000));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${sizeLabel(size)} travellers=$n');
          expect(find.text('12 seater'), findsAtLeastNWidgets(1), reason: '${sizeLabel(size)} travellers=$n');
        }
      }
    });
  });

  testWidgets('five sizes', (tester) async {
    for (final empty in [false, true]) {
      for (final size in fiveSizes) {
        final repo = FakeTaxiRepo();
        if (empty) repo.placesAnswer = TaxiOk(_emptyPickup());
        final c = _controller(repo);
        await _pump(tester, c, size: size);
        expect(tester.takeException(), isNull, reason: '${sizeLabel(size)} empty=$empty');
        if (empty) {
          await _tapKey(tester, 'taxi_pickup_skip');
        } else {
          await _pickKathgodam(tester);
        }
        await _next(tester);
        await tester.drag(find.byKey(const ValueKey('taxi_step_sightseeing')), const Offset(0, -4000));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '${sizeLabel(size)} sightseeing empty=$empty');
        await _next(tester);
        if (!empty) await _tapKey(tester, 'taxi_drop_other');
        expect(tester.takeException(), isNull, reason: '${sizeLabel(size)} drop picker');
        await _tapKey(tester, 'taxi_drop_2738820');
        await _next(tester);
        await tester.drag(find.byKey(const ValueKey('taxi_step_car')), const Offset(0, -4000));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '${sizeLabel(size)} car empty=$empty');
        expect(find.byKey(const ValueKey('taxi_request_send')), findsOneWidget);
      }
    }
  });
}
