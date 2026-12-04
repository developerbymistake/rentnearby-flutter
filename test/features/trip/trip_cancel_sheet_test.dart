import 'package:bakhli/features/trip/controllers/trip_enquiry_controller.dart';
import 'package:bakhli/features/trip/data/trip_enquiry_repository.dart';
import 'package:bakhli/features/trip/models/trip_enquiry_model.dart';
import 'package:bakhli/features/trip/trip_strings.dart';
import 'package:bakhli/features/trip/widgets/trip_cancel_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Repo extends TripEnquiryRepository {
  final cancelled = <(String, String?)>[];

  @override
  Future<TripEnquiryModel> cancel(String enquiryId, {String? reason}) async {
    cancelled.add((enquiryId, reason));
    return TripEnquiryModel.fromJson({'id': enquiryId, 'kind': 'Stay', 'status': 'CancelledByTraveller'});
  }
}

TripEnquiryModel _enquiry(String kind) => TripEnquiryModel.fromJson({
      'id': 'e1',
      'kind': kind,
      'listingId': 'l1',
      'listingName': 'Hotel Naini Palace',
      'checkIn': '2030-12-12',
      'checkOut': '2030-12-14',
      'status': 'ConfirmedByBoth',
    });

Future<void> _open(WidgetTester t, String kind) async {
  await t.pumpWidget(GetMaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => TripCancelSheet.show(context, enquiry: _enquiry(kind), ownerSide: false),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
}

void main() {
  late _Repo repo;

  setUp(() {
    Get.testMode = true;
    repo = _Repo();
    Get.put(TripEnquiryController(repo: repo), permanent: true);
  });
  tearDown(() => Get.reset());

  testWidgets('traveller stay cancel sends the trimmed optional reason', (t) async {
    await _open(t, 'Stay');
    expect(find.text(TripStrings.reasonOptional), findsOneWidget);
    await t.enterText(find.byType(TextField), '  Plans changed  ');
    await t.tap(find.text(TripStrings.cancelBooking));
    await t.pumpAndSettle();
    expect(repo.cancelled, [('e1', 'Plans changed')]);
  });

  testWidgets('traveller stay cancel without a reason sends none', (t) async {
    await _open(t, 'Stay');
    await t.tap(find.text(TripStrings.cancelBooking));
    await t.pumpAndSettle();
    expect(repo.cancelled, [('e1', null)]);
  });

  testWidgets('traveller taxi cancel has no reason box', (t) async {
    await _open(t, 'Taxi');
    expect(find.byType(TextField), findsNothing);
    expect(find.text(TripStrings.reasonOptional), findsNothing);
  });
}
