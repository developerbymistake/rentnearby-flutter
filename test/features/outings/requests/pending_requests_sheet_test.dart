import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:bakhli/features/outings/requests/pending_requests_sheet.dart';
import 'package:bakhli/features/outings/requests/requests_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import 'requests_test_kit.dart';

Map<String, dynamic> page(List<Map<String, dynamic>> rows) => envelope({'items': rows, 'nextCursor': null});

final twoRows = [requestRow('r1', 'Aman', age: 26, city: 'Delhi', active: 'active today'), requestRow('r2', 'Riya', age: 24, city: 'Noida', viaLink: true, friend: true)];

Widget host() => SheetHost(open: (c) => PendingRequestsSheet.show(c, tripId));

void main() {
  late RequestsKit kit;

  setUp(() {
    kit = RequestsKit();
    kit.catchPrompts();
  });

  tearDown(() {
    OutingLimitPrompt.debugReset();
    Get.reset();
  });

  testWidgets('11: two rows with name, age, city, active line, chips and the footer line', (t) async {
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(twoRows));
    await pumpRequests(t, host());
    await openHost(t);
    expect(find.text(OutingStrings.pendingRequests(2)), findsOneWidget);
    expect(find.text('Aman, 26'), findsOneWidget);
    expect(find.text('Delhi, active today'), findsOneWidget);
    expect(find.text(OutingStrings.viaLink), findsOneWidget);
    expect(find.text(OutingStrings.friendsTitle), findsOneWidget);
    expect(find.text(OutingStrings.acceptedJoinChat), findsOneWidget);
    expect(find.byKey(PendingRequestsSheet.acceptKey('r1')), findsOneWidget);
    final accept = t.getRect(find.byKey(PendingRequestsSheet.acceptKey('r1')));
    expect(accept.top, greaterThan(t.getRect(find.text('Aman, 26')).bottom), reason: 'the buttons sit under the person');
    expect(accept.left, greaterThan(t.getRect(find.byKey(PendingRequestsSheet.declineKey('r1'))).left));
  });

  testWidgets('11b: no requests keeps the title with one line under it', (t) async {
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(const []));
    await pumpRequests(t, host());
    await openHost(t);
    expect(find.text(OutingStrings.pendingRequests(0)), findsOneWidget);
    expect(find.byKey(PendingRequestsSheet.emptyKey), findsOneWidget);
    expect(find.text(OutingStrings.noRequests), findsOneWidget);
  });

  testWidgets('accept removes the row at once; after the last row the sheet is the empty state; the top edge never moves', (t) async {
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(twoRows));
    kit.t.when('POST', OutingPaths.acceptJoin('r1'), (_) => envelope(null));
    kit.t.when('POST', OutingPaths.acceptJoin('r2'), (_) => envelope(null));
    await pumpRequests(t, host());
    await openHost(t);
    final top = t.getRect(find.byKey(PendingRequestsSheet.sheetKey)).top;
    await t.tap(find.byKey(PendingRequestsSheet.acceptKey('r1')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text(OutingStrings.pendingRequests(1)), findsOneWidget);
    expect(t.getRect(find.byKey(PendingRequestsSheet.sheetKey)).top, top);
    await t.tap(find.byKey(PendingRequestsSheet.acceptKey('r2')));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byKey(PendingRequestsSheet.emptyKey), findsOneWidget);
    expect(t.getRect(find.byKey(PendingRequestsSheet.sheetKey)).top, top);
  });

  testWidgets('TripFull on accept keeps the row and shows No seats left (ER4)', (t) async {
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(twoRows));
    kit.t.when('POST', OutingPaths.acceptJoin('r1'), (c) => throw refusal(c.path, 409, 'TripFull'));
    await pumpRequests(t, host());
    await openHost(t);
    await t.tap(find.byKey(PendingRequestsSheet.acceptKey('r1')));
    await pumpToast(t, const Duration(milliseconds: 400));
    expect(find.text('Aman, 26'), findsOneWidget);
    expect(find.text(RequestsStrings.noSeatsToast), findsOneWidget);
    expect(find.text(OutingStrings.pendingRequests(2)), findsOneWidget);
    await drainToasts(t);
  });

  testWidgets('decline removes the row; a request that already ended stays out and says it is closed', (t) async {
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(twoRows));
    kit.t.when('POST', OutingPaths.declineJoin('r1'), (_) => envelope(null));
    kit.t.when('POST', OutingPaths.declineJoin('r2'), (c) => throw refusal(c.path, 409, 'JoinRequestGone'));
    await pumpRequests(t, host());
    await openHost(t);
    await t.tap(find.byKey(PendingRequestsSheet.declineKey('r1')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(PendingRequestsSheet.declineKey('r2')));
    await pumpToast(t, const Duration(milliseconds: 400));
    expect(find.byKey(PendingRequestsSheet.emptyKey), findsOneWidget);
    expect(find.text(ErrorMessages.requestClosed), findsOneWidget);
    await drainToasts(t);
  });

  testWidgets('load error shows Retry; retry loads the rows', (t) async {
    var fail = true;
    kit.t.when('GET', OutingPaths.joinRequests(tripId), (c) {
      if (fail) throw refusal(c.path, 500, 'Boom');
      return page(twoRows);
    });
    await pumpRequests(t, host());
    await openHost(t);
    expect(find.text(OutingStrings.retry), findsOneWidget);
    fail = false;
    await t.tap(find.text(OutingStrings.retry));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Aman, 26'), findsOneWidget);
  });

  group('ST1: rows at 7 sizes x text 1.0 / 1.3 (buttons wrap under the name)', () {
    testSevenSizes('pending requests sheet', () => host(), check: (t, size, scale) async {
      kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(twoRows));
      await openHost(t);
      expect(t.takeException(), isNull);
      final accept = t.getRect(find.byKey(PendingRequestsSheet.acceptKey('r1')));
      final name = t.getRect(find.text('Aman, 26'));
      if (size.width < 360 || scale > 1.15) {
        expect(accept.top, greaterThan(name.bottom), reason: 'buttons wrap under the name');
      }
      expect(accept.right, lessThanOrEqualTo(size.width));
    });
  });

  group('goldens', () {
    testWidgets('frame 11', (t) async {
      kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(twoRows.take(2).toList()));
      await pumpRequests(t, host());
      await openHost(t);
      await expectLater(find.byKey(PendingRequestsSheet.sheetKey), matchesGoldenFile(golden('11')));
    });

    testWidgets('frame 11b', (t) async {
      kit.t.when('GET', OutingPaths.joinRequests(tripId), (_) => page(const []));
      await pumpRequests(t, host());
      await openHost(t);
      await expectLater(find.byKey(PendingRequestsSheet.sheetKey), matchesGoldenFile(golden('11b')));
    });
  });

  test('the kind words the gender refusal', () {
    expect(OutingStrings.cannotJoinThis('Aman', OutingKind.event), 'Aman cannot join this event.');
  });
}
