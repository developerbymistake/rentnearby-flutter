import 'package:bakhli/features/outings/dates/travel_details_gate.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'travel_details_screen_test.dart' show exactTravel, roughTravel;

void main() {
  late List<String> opened;
  late bool? answer;

  setUp(() {
    opened = [];
    answer = true;
    TravelDetailsGate.open = (tripId, mode) async {
      opened.add('$tripId:${mode.name}');
      return answer;
    };
  });

  testWidgets('exact dates pass straight; rough dates open the travel details screen first (14f / 14k)', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final ctx = tester.element(find.byType(SizedBox));
    expect(await TravelDetailsGate.ensureExact(ctx, exactTravel().card, TravelPurpose.taxi), isTrue);
    expect(opened, isEmpty);
    final rough = roughTravel().card;
    expect(await TravelDetailsGate.ensureExact(ctx, rough, TravelPurpose.stay), isTrue);
    expect(opened, ['${rough.tripId}:stay']);
    answer = false;
    expect(await TravelDetailsGate.ensureExact(ctx, rough, TravelPurpose.taxi), isFalse);
  });

  testWidgets('an event needs no dates for a taxi and never runs a stay', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final ctx = tester.element(find.byType(SizedBox));
    final event = Outing.parse({
      'tripId': 'e1',
      'kind': 'event',
      'title': 'Lake clean-up',
      'city': {'key': 1, 'name': 'Nainital'},
      'when': {'mode': 'at', 'eventAt': '2026-12-07T12:30:00Z'},
      'myState': 'owner',
    });
    expect(await TravelDetailsGate.ensureExact(ctx, event, TravelPurpose.taxi), isTrue);
    expect(await TravelDetailsGate.ensureExact(ctx, event, TravelPurpose.stay), isFalse);
    expect(opened, isEmpty);
  });

  test('TripDatesRequired opens the screen once and retries once; other answers do not', () async {
    var calls = 0;
    final r = await TravelDetailsGate.retryOnce<String>('t1', TravelPurpose.taxi, () async => ++calls == 1 ? 'dates' : 'ok', (v) => v == 'dates');
    expect(r, 'ok');
    expect(calls, 2);
    expect(opened, ['t1:taxi']);

    calls = 0;
    opened.clear();
    answer = null;
    final kept = await TravelDetailsGate.retryOnce<String>('t1', TravelPurpose.stay, () async => ++calls == 1 ? 'dates' : 'ok', (v) => v == 'dates');
    expect(kept, 'dates', reason: 'the user closed the screen: no second call');
    expect(calls, 1);

    calls = 0;
    final plain = await TravelDetailsGate.retryOnce<String>('t1', TravelPurpose.stay, () async => 'ok', (v) => v == 'dates');
    expect(plain, 'ok');
    expect(TravelDetailsGate.isDatesRequiredType('TripDatesRequired'), isTrue);
  });
}
