import 'package:bakhli/features/explore/next_up/next_up_models.dart';
import 'package:bakhli/features/explore/next_up/next_up_rows.dart';
import 'package:bakhli/features/outings/list/outing_format.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'next_up_kit.dart';

List<String> _rows(Map<String, dynamic> j, {bool stays = true, bool taxi = true}) => [
      for (final r in NextUpRules.rows(itemOf(j), staysOn: stays, taxiOn: taxi)) '${r.title}|${r.line}|${r.pill}|${r.action.name}',
    ];

NextUpRow _row(Map<String, dynamic> j, NextUpRowKind kind) => NextUpRules.rows(itemOf(j), staysOn: true, taxiOn: true).firstWhere((r) => r.kind == kind);

void main() {
  group('parse', () {
    test('the contract sample: four items in the served order', () {
      final f = NextUpFeed.fromJson(nextUpSample());
      expect(f.asOf, DateTime(2026, 11, 27));
      expect(f.items.map((i) => i.tripId), [ownerPlanId, memberEventId]);
      final all = [for (final j in nextUpSample()['items'] as List) itemOf(j as Map<String, dynamic>)];
      expect(all.first.taxi!.requestId, requestId);
      expect(all[1].stay, isNull);
      expect(all.last.money!.amount, 450);
    });

    test('the contract sample carries visibility (private included) and the faces', () {
      final all = [for (final j in nextUpSample()['items'] as List) itemOf(j as Map<String, dynamic>)];
      expect(all.map((i) => i.visibility), [OutingVisibility.public, OutingVisibility.friends, OutingVisibility.private, OutingVisibility.public]);
      expect(all.first.going.map((p) => p.initial), ['R', 'A']);
      expect(all.first.going.first.seed, '66666666-6666-4666-8666-666666666666');
      expect(all.first.going.first.photoUrl, 'https://x.test/r.jpg');
      expect(all.every((i) => i.going.isNotEmpty), isTrue);
    });

    test('empty answer; unknown phase and a row without an id are dropped; at most two', () {
      expect(NextUpFeed.fromJson(feedJson([])).items, isEmpty);
      expect(NextUpItem.tryParse(itemJson(phase: 'later')), isNull);
      expect(NextUpItem.tryParse(itemJson(tripId: '')), isNull);
      expect(NextUpFeed.fromJson(feedJson([for (var i = 0; i < 8; i++) itemJson(tripId: 't$i')])).items.length, 2);
    });

    test('visibility, the faces and former come through; absent = none', () {
      final i = itemOf(itemJson(more: {
        'visibility': 'friends',
        'former': true,
        'going': [
          {'userId': 'u1', 'initial': 'R'},
          {'userId': 'u2', 'initial': 'A', 'photoUrl': 'p'},
        ],
      }));
      expect((i.visibility, i.former), (OutingVisibility.friends, true));
      expect(i.going, [(initial: 'R', seed: 'u1', photoUrl: null), (initial: 'A', seed: 'u2', photoUrl: 'p')]);
      final bare = itemOf(itemJson());
      expect((bare.visibility, bare.former, bare.going.length), (null, false, 0));
    });

    test('an ended plan is shown only while money is open for me', () {
      for (final (state, shown) in [('owe', true), ('owed', true), ('confirm', true), ('settled', false), ('none', false)]) {
        final item = NextUpItem.tryParse(itemJson(phase: 'ended', more: {'money': money(state)}));
        expect(item != null, shown, reason: state);
      }
      expect(NextUpItem.tryParse(itemJson(phase: 'ended')), isNull);
    });
  });

  group('rows per case (mock #triprem)', () {
    test('A: owner plan, nothing picked, two waiting', () {
      expect(_rows(itemJson(more: {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': true, 'joinRequests': 2})), [
        'Stay|Not picked yet|Find|stayFlow',
        'Taxi|Not picked yet|Request|taxiFlow',
        'Join requests|2 waiting|Review|requests',
      ]);
    });

    test('A: nobody waiting = no Join requests row', () {
      expect(_rows(itemJson(more: {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': true})).length, 2);
    });

    test('more than 12 going (no Request): the owner gets the list', () {
      for (final more in [
        {'stay': part('none'), 'taxi': part('none'), 'canRequestTaxi': false},
        {'stay': part('none'), 'taxi': part('none')},
      ]) {
        expect(_rows(itemJson(goingCount: 14, more: more))[1], 'Taxi|Not picked yet|Find|taxiList');
      }
    });

    test('more than 12 going with an active request still opens it', () {
      final r = _row(itemJson(goingCount: 14, more: {'taxi': part('asked', source: 'request', request: requestId), 'canRequestTaxi': true}), NextUpRowKind.taxi);
      expect((r.pill, r.action, r.requestId), ('View', NextUpAction.taxiStatus, requestId));
    });

    for (final (state, line, pill, action, done) in [
      ('none', 'Not picked yet', 'Find', NextUpAction.stayFlow, false),
      ('asked', 'Waiting for reply', 'View', NextUpAction.stayReplies, false),
      ('offered', 'Reply received', 'View', NextUpAction.stayReplies, false),
      ('booked', 'Hill View · booked', 'Booked', NextUpAction.stayEnquiry, true),
    ]) {
      test('owner stay $state', () {
        final r = _row(itemJson(more: {'stay': part(state, source: 'enquiry', enquiryId: 'e1', name: 'Hill View'), 'taxi': part('none')}), NextUpRowKind.stay);
        expect((r.line, r.pill, r.action, r.done), (line, pill, action, done));
        if (state != 'none') expect(r.enquiryId, 'e1');
      });
    }

    for (final (source, state, pill, action) in [
      ('request', 'asked', 'View', NextUpAction.taxiStatus),
      ('request', 'offered', 'View', NextUpAction.taxiStatus),
      ('request', 'booked', 'Booked', NextUpAction.taxiStatus),
      ('enquiry', 'asked', 'View', NextUpAction.taxiEnquiry),
      ('enquiry', 'booked', 'Booked', NextUpAction.taxiEnquiry),
    ]) {
      test('owner taxi $state from $source', () {
        final r = _row(
          itemJson(more: {'taxi': part(state, source: source, enquiryId: 'e2', request: source == 'request' ? requestId : null)}),
          NextUpRowKind.taxi,
        );
        expect((r.pill, r.action), (pill, action));
      });
    }

    test('B: joined plan before the start: own stay and taxi and chat, no expenses', () {
      expect(_rows(itemJson(role: 'member')), [
        'Stay|Your own room|Find|stayList',
        'Taxi|Your own ride|Find|taxiList',
        'Group chat|3 going|Open|chat',
      ]);
    });

    test('B: a member never gets owner state even if it were sent', () {
      final rows = _rows(itemJson(role: 'member', more: {'stay': part('booked'), 'taxi': part('booked'), 'joinRequests': 3, 'canRequestTaxi': true}));
      expect(rows.join(), isNot(contains('booked')));
      expect(rows.join(), isNot(contains('Join requests')));
      expect(rows.join(), isNot(contains('Request|')));
    });

    test('running plan: the owner leads with Expenses (Add), a member with Group chat (View)', () {
      expect(_rows(itemJson(phase: 'running')), ['Expenses|Add what you spend|Add|expenses', 'Group chat|3 going|Open|chat']);
      expect(_rows(itemJson(phase: 'running', role: 'member')), ['Group chat|3 going|Open|chat', 'Expenses|See your share|View|expenses']);
    });

    test('C: owner event: taxi and requests only', () {
      expect(_rows(itemJson(kind: 'event', more: {'taxi': part('none'), 'canRequestTaxi': true, 'joinRequests': 2})), [
        'Taxi|Not picked yet|Request|taxiFlow',
        'Join requests|2 waiting|Review|requests',
      ]);
    });

    test('C2: joined event: own taxi and chat; no stay, no expenses', () {
      expect(_rows(itemJson(kind: 'event', role: 'member', goingCount: 4)), ['Taxi|Your own ride|Find|taxiList', 'Group chat|4 going|Open|chat']);
    });

    test('event day: owner sees the booked taxi and chat', () {
      expect(
        _rows(itemJson(kind: 'event', phase: 'running', goingCount: 4, more: {'taxi': part('booked', source: 'request', request: requestId, name: 'Rakesh Singh')})),
        ['Taxi|Rakesh Singh · booked|Booked|taxiStatus', 'Group chat|4 going|Open|chat'],
      );
    });

    test('a switched off tab leaves out only its row', () {
      final j = itemJson(role: 'member');
      expect(_rows(j, stays: false).map((r) => r.split('|').first), ['Taxi', 'Group chat']);
      expect(_rows(j, taxi: false).map((r) => r.split('|').first), ['Stay', 'Group chat']);
    });

    test('running owner keeps the booked stay and taxi after expenses and chat', () {
      final j = itemJson(phase: 'running', more: {'stay': part('booked', name: 'Hill View'), 'taxi': part('booked', source: 'request', request: requestId)});
      expect(_rows(j).map((r) => r.split('|').first), ['Expenses', 'Group chat', 'Stay', 'Taxi']);
      final open = itemJson(phase: 'running', more: {'stay': part('asked'), 'taxi': part('none')});
      expect(_rows(open).map((r) => r.split('|').first), ['Expenses', 'Group chat']);
    });

    test('a member has no expenses before the start, a ride member no taxi', () {
      expect(_rows(itemJson(kind: 'ride', role: 'member')).map((r) => r.split('|').first), ['Stay', 'Group chat']);
    });
  });

  group('E: after the end', () {
    String one(Map<String, dynamic> m, {String role = 'member'}) => _rows(itemJson(role: role, phase: 'ended', more: {'money': m})).single;

    test('owe', () {
      expect(one(money('owe', name: 'Aman')), 'Expenses|You owe Aman ₹450|Settle up|settleUp');
      expect(one(money('owe', people: 2, amount: 1200)), 'Expenses|You owe ₹1,200|Settle up|settleUp');
    });

    test('owed', () {
      expect(one(money('owed', amount: 900, people: 2), role: 'owner'), 'Expenses|2 people owe you ₹900|View|settleUp');
      expect(one(money('owed', name: 'Neha')), 'Expenses|Neha owes you ₹450|View|settleUp');
      expect(one(money('owed')), 'Expenses|1 person owes you ₹450|View|settleUp');
    });

    test('a former member goes to their share only', () {
      final r = NextUpRules.rows(itemOf(itemJson(role: 'member', phase: 'ended', more: {'former': true, 'money': money('owe', name: 'Aman')})), staysOn: true, taxiOn: true);
      expect((r.single.kind, r.single.action), (NextUpRowKind.expenses, NextUpAction.myShare));
    });

    test('a payment waiting for my answer', () => expect(one(money('confirm')), 'Expenses|Confirm payments you got|View|settleUp'));

    test('frozen = view only, the summary', () {
      expect(one(money('owe', name: 'Aman', frozen: true)), 'Expenses|You owe Aman ₹450|View|moneySummary');
      expect(one(money('owed', frozen: true)), 'Expenses|1 person owes you ₹450|View|moneySummary');
    });
  });

  group('header', () {
    test('badge', () {
      expect(NextUpRules.badge(itemOf(itemJson(daysLeft: 15))), 'In 15 days');
      expect(NextUpRules.badge(itemOf(itemJson(daysLeft: 1))), 'Tomorrow');
      expect(NextUpRules.badge(itemOf(itemJson(phase: 'running'))), 'Today');
      expect(NextUpRules.badge(itemOf(itemJson(phase: 'ended', more: {'money': money('owe')}))), 'Settle up');
    });

    test('a ride on the extra stay morning drops Today and keeps its date', () {
      final ride = itemJson(kind: 'ride', phase: 'running', more: {'startDate': '2026-11-26', 'endDate': '2026-11-26', 'eventAt': '2026-11-26T01:00:00Z', 'dayNumber': 2});
      final at = DateTime.utc(2026, 11, 26, 1).toLocal();
      expect(NextUpRules.badge(itemOf(ride)), '');
      expect(NextUpRules.sub(itemOf(ride)), '${OutingFormat.day(at)} · ${OutingFormat.time(at)}');
      expect(NextUpRules.badge(itemOf({...ride, 'dayNumber': 1})), 'Today');
    });

    test('sub line: dates, You joined, Day N of M, ended, event time', () {
      expect(NextUpRules.sub(itemOf(itemJson())), 'Dec 12 – Dec 14');
      expect(NextUpRules.sub(itemOf(itemJson(role: 'member'))), 'You joined · Dec 12 – Dec 14');
      expect(NextUpRules.sub(itemOf(itemJson(role: 'member', phase: 'running'))), 'Day 1 of 3');
      expect(NextUpRules.sub(itemOf(itemJson(role: 'member', phase: 'ended', more: {'money': money('owe')}))), 'Dec 12 – Dec 14 · ended');
      final at = DateTime.utc(2026, 12, 12, 12, 30).toLocal();
      expect(NextUpRules.sub(itemOf(itemJson(kind: 'event', role: 'member'))), 'You joined · ${OutingFormat.day(at)} · ${OutingFormat.time(at)}');
    });

    test('everything booked and nobody waiting: booked columns, group chat last', () {
      final all = itemJson(more: {'stay': part('booked'), 'taxi': part('booked')});
      expect(NextUpRules.isSmall(itemOf(all)), isTrue);
      expect(NextUpRules.sub(itemOf(all)), 'Stay and taxi booked');
      expect(_rows(all).map((r) => r.split('|').first), ['Stay', 'Taxi', 'Group chat']);
      expect(_rows(all, stays: false).map((r) => r.split('|').first), ['Taxi', 'Group chat']);
      final ride = itemJson(kind: 'ride', more: {'stay': part('booked')});
      expect(_rows(ride).map((r) => r.split('|').first), ['Stay', 'Group chat']);
      final event = itemJson(kind: 'event', more: {'taxi': part('booked')});
      expect(NextUpRules.sub(itemOf(event)), 'Taxi booked');
      for (final not in [
        itemJson(more: {'stay': part('booked'), 'taxi': part('booked'), 'joinRequests': 1}),
        itemJson(more: {'stay': part('offered'), 'taxi': part('booked')}),
        itemJson(role: 'member', more: {'stay': part('booked'), 'taxi': part('booked')}),
        itemJson(phase: 'running', more: {'stay': part('booked'), 'taxi': part('booked')}),
      ]) {
        expect(NextUpRules.isSmall(itemOf(not)), isFalse);
      }
    });
  });
}
