import 'package:bakhli/features/trip/models/trip_enquiry_model.dart';
import 'package:bakhli/features/trip/trip_strings.dart';
import 'package:bakhli/widgets/trip_report_traveller_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/buddy/buddies/buddies_fakes.dart';

void main() {
  testWidgets('the traveller report sheet lists the person reasons', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => TripReportTravellerSheet.show(context,
                enquiry: TripEnquiryModel.fromJson(const {'id': 'e1'}), api: FakeBuddiesApi()),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text(TripStrings.sendReport), findsOneWidget);
    for (final reason in reasons) {
      expect(find.text(reason.name), findsOneWidget);
    }
  });
}
