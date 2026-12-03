import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('trip-plan with open myEnquiries opens My enquiries even with a row', () {
    final t = AppRoutes.liveTarget('/trip-plan', {'tripId': 't1', 'row': 'r1', 'open': 'myEnquiries', 'enquiryId': 'e1', 'bucket': 'offers'})!;
    expect(t.route, AppRoutes.myEnquiries);
    expect(t.args, {'enquiryId': 'e1', 'bucket': 'offers'});
  });

  test('my-trips with open myEnquiries opens My enquiries', () {
    final t = AppRoutes.liveTarget('/my-trips', {'open': 'myEnquiries', 'enquiryId': 'e2', 'similar': true})!;
    expect(t.route, AppRoutes.myEnquiries);
    expect(t.args, {'enquiryId': 'e2', 'similar': true});
  });

  test('trip-plan with a row and no open opens the outing page of that trip', () {
    final t = AppRoutes.liveTarget('/trip-plan', {'tripId': 't1', 'row': 'r1'})!;
    expect(t.route, OutingRouteNames.page);
    expect(t.args, {OutingRouteArgs.tripId: 't1'});
  });

  test('notices for the removed saved journey pages open taxi browse', () {
    for (final old in ['/my-journeys', '/saved-journey']) {
      expect(AppRoutes.isRegistered(old), isFalse, reason: old);
      final t = AppRoutes.liveTarget(old, {'journeyId': 'j1', 'id': 'j1'})!;
      expect(t.route, AppRoutes.taxiBrowse, reason: old);
      expect(t.args, isNull, reason: old);
    }
    expect(AppRoutes.isRegistered(AppRoutes.taxiBrowse), isTrue);
  });
}
