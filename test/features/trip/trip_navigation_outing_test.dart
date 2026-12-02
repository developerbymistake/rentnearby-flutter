import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/dates/travel_details_gate.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/trip/controllers/trip_taxi_request_controller.dart';
import 'package:bakhli/features/trip/models/taxi_request_models.dart';
import 'package:bakhli/features/trip/trip_navigation.dart';
import 'package:bakhli/features/trip/utils/taxi_result.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../taxi_request/taxi_request_controller_fakes.dart';

Outing _outing({String kind = 'plan', Map<String, dynamic>? when}) => Outing.parse({
      'tripId': 't1',
      'kind': kind,
      'title': 'Nainital',
      'city': {'key': 1, 'name': 'Nainital'},
      'when': when ?? {'mode': 'exact', 'startDate': '2026-12-18', 'endDate': '2026-12-21'},
      'myState': 'owner',
      'locked': false,
    });

// The APP-5 seams of LANES 2.4: TripNavigation.openTaxiFlow / openStayFlow(context, Outing).
void main() {
  late List<String> routes;
  late List<String> gate;

  Future<BuildContext> app(WidgetTester t, {TaxiResult<TaxiRequest?>? current}) async {
    routes = [];
    gate = [];
    TravelDetailsGate.open = (id, mode) async {
      gate.add(mode.name);
      return true;
    };
    final repo = FakeTaxiRepo()
      ..getAnswer = (id) => current is TaxiOk<TaxiRequest?> && current.value != null ? TaxiOk(current.value!) : const TaxiNotFound<TaxiRequest>();
    Get.put(TripTaxiRequestController(repo: repo, enquiries: FakeEnquiries(), realtime: null, refreshPlan: (_) async => true));
    GetPage page(String name) => GetPage(name: name, page: () {
          routes.add('$name ${Get.arguments}');
          return const Scaffold(body: SizedBox());
        });
    await t.pumpWidget(GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const Scaffold(body: Text('page'))),
        page(AppRoutes.tripTaxiRequest),
        page(AppRoutes.tripTaxiStatus),
        page(AppRoutes.tripStay),
      ],
    ));
    addTearDown(Get.reset);
    return t.element(find.text('page'));
  }

  // The flow future completes only when the pushed page pops: assert after the push, then pop and read the result.
  Future<bool> closeTop(WidgetTester t, Future<bool> done) async {
    Get.back<void>();
    await t.pumpAndSettle();
    return done;
  }

  testWidgets('taxi on exact dates opens the request page; no dates screen', (t) async {
    final ctx = await app(t);
    final done = TripNavigation.openTaxiFlow(ctx, _outing());
    await t.pumpAndSettle();
    expect(gate, isEmpty);
    expect(routes.single, startsWith(AppRoutes.tripTaxiRequest));
    expect(await closeTop(t, done), isTrue);
  });

  testWidgets('taxi with an active request opens its status', (t) async {
    final ctx = await app(t, current: TaxiOk(sampleRequest('taxi_request_collecting.json', change: {'tripId': 't1'})));
    final done = TripNavigation.openTaxiFlow(ctx, _outing());
    await t.pumpAndSettle();
    expect(gate, isEmpty);
    expect(routes.single, startsWith(AppRoutes.tripTaxiStatus));
    expect(await closeTop(t, done), isTrue);
  });

  testWidgets('rough dates open the travel details screen first, then Find stay', (t) async {
    final ctx = await app(t);
    final done = TripNavigation.openStayFlow(ctx, _outing(when: {'mode': 'rough', 'months': 2}));
    await t.pumpAndSettle();
    expect(gate, ['stay']);
    expect(routes.single, allOf(startsWith(AppRoutes.tripStay), contains('tripId: t1')));
    expect(await closeTop(t, done), isTrue);
  });

  testWidgets('an event: taxi goes straight to the request, a stay never opens', (t) async {
    final ctx = await app(t);
    final event = _outing(kind: 'event', when: {'mode': 'at', 'eventAt': '2026-12-07T12:30:00Z'});
    expect(await TripNavigation.openStayFlow(ctx, event), isFalse);
    await t.pumpAndSettle();
    expect(routes, isEmpty);
    final done = TripNavigation.openTaxiFlow(ctx, event);
    await t.pumpAndSettle();
    expect(gate, isEmpty);
    expect(routes.single, startsWith(AppRoutes.tripTaxiRequest));
    expect(await closeTop(t, done), isTrue);
  });
}
