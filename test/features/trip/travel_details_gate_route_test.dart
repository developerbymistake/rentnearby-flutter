import 'package:bakhli/features/outings/dates/travel_details_gate.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

// G1: the real opener pushes the travel details route registered as an untyped GetPage (trip_routes.dart);
// a typed push threw "GetPageRoute<dynamic> is not a subtype of Route<bool?>?" and Taxi / Stay never opened.
void main() {
  tearDown(Get.reset);

  Future<void> pumpApp(WidgetTester tester, Object? popWith) async {
    await tester.pumpWidget(GetMaterialApp(
      home: const Scaffold(body: Text('plan')),
      getPages: [
        GetPage(
          name: OutingRouteNames.travelDetails,
          page: () => Builder(
            builder: (context) => Scaffold(
              body: TextButton(onPressed: () => Navigator.of(context).pop(popWith), child: const Text('Save')),
            ),
          ),
        ),
      ],
    ));
  }

  Future<Object?> openAndSave(WidgetTester tester, Future<Object?> Function() run) async {
    Object? result;
    Object? error;
    run().then((v) => result = v, onError: (Object e) => error = e);
    await tester.pumpAndSettle();
    expect(error, isNull);
    expect(find.text('Save'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(error, isNull);
    return result;
  }

  testWidgets('rough dates: the real opener pushes the untyped route and a save lets Taxi / Stay go on', (tester) async {
    await pumpApp(tester, true);
    var calls = 0;
    final r = await openAndSave(
      tester,
      () => TravelDetailsGate.retryOnce<String>('t1', TravelPurpose.taxi, () async => ++calls == 1 ? 'dates' : 'ok', (v) => v == 'dates'),
    );
    expect(r, 'ok');
    expect(calls, 2);
  });

  testWidgets('a pop with no bool (back) keeps the flow stopped without a cast error', (tester) async {
    await pumpApp(tester, 'not a bool');
    var calls = 0;
    final r = await openAndSave(
      tester,
      () => TravelDetailsGate.retryOnce<String>('t1', TravelPurpose.stay, () async => ++calls == 1 ? 'dates' : 'ok', (v) => v == 'dates'),
    );
    expect(r, 'dates');
    expect(calls, 1);
  });
}
