import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/banned_members_screen.dart';
import 'package:bakhli/features/outings/requests/outing_members_sheet.dart';
import 'package:bakhli/features/outings/requests/person_row.dart';
import 'package:bakhli/features/outings/requests/requests_strings.dart';
import 'package:bakhli/widgets/verified_tick.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/five_sizes.dart';
import 'requests_test_kit.dart';

Map<String, dynamic> member(String? id, String name, {String role = 'member', String friend = 'none', int? age = 26, String? city = 'Delhi',
  bool? verified,
}) => {
      'userId': id,
      'name': name,
      'photoUrl': null,
      'initial': name.substring(0, 1),
      'role': role,
      'joinedVia': 'Request',
      'friend': {'state': friend},
      'age': age,
      'homeCity': city,
  if (verified != null) 'verified': verified,
};

final ownerOuting = Outing.parse({
  ...sample('outing_card_owner.json'),
  'title': 'Nainital trip',
  'goingCount': 3,
  'when': {'mode': 'exact', 'startDate': '2026-12-06', 'endDate': '2026-12-08'},
});

void main() {
  late RequestsKit kit;

  setUp(() {
    kit = RequestsKit();
    kit.t.when('GET', OutingPaths.members(tripId), (_) => envelope({
          'items': [
            member('u-dev', 'Dev', role: 'admin', friend: 'self', age: null, city: null),
            member('u-aman', 'Aman', age: 26, city: 'Delhi', verified: true),
            member('u-riya', 'Riya', age: 24, city: 'Noida'),
            member(null, 'Traveller', age: null, city: null),
          ],
          'nextCursor': null,
        }));
  });

  tearDown(Get.reset);

  Widget host({Future<bool> Function(BuildContext, dynamic)? confirm}) => SheetHost(
        open: (c) => showModalBottomSheet<void>(
          context: c,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => OutingMembersSheet(tripId: tripId, outing: ownerOuting, repo: kit.reads, confirmRemove: confirm == null ? null : (ctx, m) => confirm(ctx, m)),
        ),
      );

  testWidgets('C2: group header, MEMBERS, owner marked Admin, Remove on members, a blocked co-member has no Remove', (t) async {
    await pumpRequests(t, host());
    await openHost(t);
    expect(find.text('Nainital trip'), findsOneWidget);
    expect(find.text(OutingStrings.membersLine(3, 'Dec 6', 'Nainital')), findsOneWidget);
    expect(OutingStrings.membersLine(1, 'Dec 6', 'Nainital'), '1 member · Dec 6 · Nainital');
    expect(find.text(OutingStrings.membersCaps), findsOneWidget);
    expect(find.text(OutingStrings.admin), findsOneWidget);
    expect(find.text(OutingStrings.you), findsOneWidget);
    expect(find.byKey(OutingMembersSheet.removeKey('u-aman')), findsOneWidget);
    expect(find.byKey(OutingMembersSheet.removeKey('u-dev')), findsNothing);
    expect(find.text('Traveller'), findsOneWidget);
    expect(find.text(OutingStrings.remove), findsNWidgets(2));
    },
  );

  testWidgets(
    'D-8 and N-23: a verified member shows the blue tick, others none; age is never shown',
    (t) async {
      await pumpRequests(t, host());
      await openHost(t);
      expect(find.byKey(VerifiedTick.tickKey), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(OutingMembersSheet.rowKey('u-aman')),
          matching: find.byKey(VerifiedTick.tickKey),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(OutingMembersSheet.rowKey('u-riya')),
          matching: find.byKey(VerifiedTick.tickKey),
        ),
        findsNothing,
      );
      expect(find.text('Aman'), findsOneWidget);
      expect(find.textContaining('26'), findsNothing);
  });

  testWidgets('a plan on a spot shows the spot and the city in the header line', (t) async {
    final spotOuting = Outing.parse({
      ...sample('outing_card_owner.json'),
      'title': 'Nainital trip',
      'goingCount': 3,
      'when': {'mode': 'exact', 'startDate': '2026-12-06', 'endDate': '2026-12-08'},
      'spot': {'spotId': 'sp-1', 'name': 'Naina Devi Temple'},
    });
    await pumpRequests(
        t,
        SheetHost(
          open: (c) => showModalBottomSheet<void>(
            context: c,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => OutingMembersSheet(tripId: tripId, outing: spotOuting, repo: kit.reads),
          ),
        ));
    await openHost(t);
    expect(find.text(OutingStrings.membersLine(3, 'Dec 6', 'Naina Devi Temple, Nainital')), findsOneWidget);
  });

  testWidgets('only a row that opens a profile is a card; my own row and a hidden member are flat', (t) async {
    await pumpRequests(t, host());
    await openHost(t);
    PersonRowLook look(String key) => t.widget<OutingPersonRow>(find.descendant(of: find.byKey(OutingMembersSheet.rowKey(key)), matching: find.byType(OutingPersonRow))).look;
    expect(look('u-aman'), PersonRowLook.card);
    expect(look('u-dev'), PersonRowLook.flat);
    expect(look('hidden_Traveller_T'), PersonRowLook.flat);
  });

  testWidgets('Remove asks first, then deletes the member and drops the row', (t) async {
    kit.t.when('DELETE', OutingPaths.member(tripId, 'u-aman'), (_) => envelope(null));
    await pumpRequests(t, host(confirm: (_, _) async => true));
    await openHost(t);
    await t.tap(find.byKey(OutingMembersSheet.removeKey('u-aman')));
    await pumpToast(t, const Duration(milliseconds: 400));
    expect(kit.callsTo('DELETE', OutingPaths.member(tripId, 'u-aman')).length, 1);
    expect(find.text('Aman'), findsNothing);
    expect(find.text(RequestsStrings.removed), findsOneWidget);
    await drainToasts(t);
  });

  testWidgets('a failed remove keeps the row (rollback)', (t) async {
    kit.t.when('DELETE', OutingPaths.member(tripId, 'u-aman'), (c) => throw refusal(c.path, 500, 'Boom'));
    await pumpRequests(t, host(confirm: (_, _) async => true));
    await openHost(t);
    await t.tap(find.byKey(OutingMembersSheet.removeKey('u-aman')));
    await pumpToast(t, const Duration(milliseconds: 400));
    expect(find.text('Aman'), findsOneWidget);
    expect(find.text(ErrorMessages.serverUnavailable), findsOneWidget);
    await drainToasts(t);
  });

  testWidgets('removing a member who already left says so and reloads the list', (t) async {
    kit.t.when('DELETE', OutingPaths.member(tripId, 'u-aman'), (c) => throw refusal(c.path, 409, 'NotOnTrip'));
    await pumpRequests(t, host(confirm: (_, _) async => true));
    await openHost(t);
    final before = kit.callsTo('GET', OutingPaths.members(tripId)).length;
    await t.tap(find.byKey(OutingMembersSheet.removeKey('u-aman')));
    await pumpToast(t, const Duration(milliseconds: 400));
    expect(find.text(ErrorMessages.personLeft), findsOneWidget);
    expect(kit.callsTo('GET', OutingPaths.members(tripId)).length, greaterThan(before));
    await drainToasts(t);
  });

  test('date line and initials', () {
    expect(OutingMembersSheet.dateLine(const OutingRough(months: 2)), OutingStrings.withinMonths(2));
    expect(OutingMembersSheet.initialsOf('Nainital trip'), 'NT');
  });

  group('C3 banned members', () {
    Widget banned() => BannedMembersScreen(tripId: tripId, repo: kit.reads);

    testWidgets('a row with Removed on and Unban; Unban is optimistic and calls the route', (t) async {
      kit.t.when('GET', OutingPaths.banned(tripId), (_) => envelope({'items': [sample('banned_member.json')], 'nextCursor': null}));
      kit.t.when('DELETE', OutingPaths.unban(tripId, '33333333-3333-4333-8333-333333333333'), (_) => envelope(null));
      await pumpRequests(t, banned());
      expect(find.text('Kabir Joshi'), findsOneWidget);
      expect(find.text(OutingStrings.removedOn('1 Dec')), findsOneWidget);
      await t.tap(find.byKey(BannedMembersScreen.unbanKey('33333333-3333-4333-8333-333333333333')));
      await pumpToast(t);
      expect(find.byKey(BannedMembersScreen.emptyKey), findsOneWidget);
      expect(find.text(OutingStrings.canAskAgain('Kabir')), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('a failed unban brings the row back', (t) async {
      kit.t.when('GET', OutingPaths.banned(tripId), (_) => envelope({'items': [sample('banned_member.json')], 'nextCursor': null}));
      kit.t.when('DELETE', OutingPaths.unban(tripId, '33333333-3333-4333-8333-333333333333'), (c) => throw refusal(c.path, 500, 'Boom'));
      await pumpRequests(t, banned());
      await t.tap(find.byKey(BannedMembersScreen.unbanKey('33333333-3333-4333-8333-333333333333')));
      await pumpToast(t);
      expect(find.text('Kabir Joshi'), findsOneWidget);
      expect(find.text(OutingStrings.failed), findsOneWidget);
      await drainToasts(t);
    });

    testWidgets('empty list: one calm line (EM1)', (t) async {
      kit.t.when('GET', OutingPaths.banned(tripId), (_) => envelope({'items': const [], 'nextCursor': null}));
      await pumpRequests(t, banned());
      expect(find.text(OutingStrings.emptyBannedTitle), findsOneWidget);
    });
  });

  group('ST1', () {
    testSevenSizes('members sheet', () => host(), check: (t, size, scale) async {
      await openHost(t);
      expect(t.takeException(), isNull);
    });
    testSevenSizes('banned members', () {
      kit.t.when('GET', OutingPaths.banned(tripId), (_) => envelope({'items': [sample('banned_member.json')], 'nextCursor': null}));
      return BannedMembersScreen(tripId: tripId, repo: kit.reads);
    });
  });

  group('goldens', () {
    testWidgets('frame C2', (t) async {
      await pumpRequests(t, host());
      await openHost(t);
      await expectLater(find.byKey(OutingMembersSheet.sheetKey), matchesGoldenFile(golden('C2')));
    });

    testWidgets('frame C3', (t) async {
      kit.t.when('GET', OutingPaths.banned(tripId), (_) => envelope({'items': [sample('banned_member.json')], 'nextCursor': null}));
      await pumpRequests(t, BannedMembersScreen(tripId: tripId, repo: kit.reads));
      await expectLater(find.byType(BannedMembersScreen), matchesGoldenFile(golden('C3')));
    });
  });
}
