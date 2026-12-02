import 'dart:convert';
import 'dart:io';

import 'package:bakhli/features/buddy/buddies/models/buddy_models.dart';
import 'package:bakhli/features/buddy/buddy_error_types.dart';
import 'package:bakhli/features/buddy/expenses/models/expense_models.dart';
import 'package:bakhli/features/buddy/ledger/models/ledger_models.dart';
import 'package:bakhli/features/buddy/notices/models/notice_models.dart';
import 'package:bakhli/features/buddy/shared/buddy_json.dart';
import 'package:bakhli/features/buddy/shared/models/person_models.dart';
import 'package:bakhli/features/buddy/sharing/models/sharing_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _dir = r'F:\Dhasu\Buddy_resume\contract_samples';

Object? _raw(String name) => jsonDecode(File('$_dir\\$name.json').readAsStringSync());
Map<String, dynamic> _map(String name) => BuddyJson.map(_raw(name));
List<Map<String, dynamic>> _list(String name) => [for (final e in _raw(name) as List) BuddyJson.map(e)];

const _rahul = '11111111-1111-4111-8111-111111111111';
const _aman = '22222222-2222-4222-8222-222222222222';
const _trip = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

void main() {
  group('buddies', () {
    test('B5 B8 B14 B16 B17', () {
      expect(BuddyPerson.fromJson(BuddyJson.map(_map('b5_accept')['buddy'])).username, 'Bakhli#73019462');
      final t = [for (final j in _map('b8_buddies_for_trip')['items'] as List) BuddyItem.fromJson(BuddyJson.map(j))];
      expect(t.map((e) => e.tripState), [BuddyTripState.joined, BuddyTripState.invited, BuddyTripState.none]);
      final bl = BlockedList.fromJson(_map('b14_blocks'));
      expect(bl.items.single.name, 'Vikas');
      final reasons = [for (final j in _list('b16_report_reasons')) ReportReason.fromJson(j)];
      expect(reasons.map((r) => r.name), ['Spam', 'Harassment', 'Fake account', 'Other']);
      expect(reasons.last.isOther, isTrue);
      final ctx = BlockContext.fromJson(_map('b17_block_context'));
      expect(ctx.tripsInCommon.single.iOwn, isTrue);
      expect(const ReportInput(reasonId: 'x', note: 'n').toJson(), {'reasonId': 'x', 'note': 'n'});
    });
  });

  group('sharing', () {
    test('S1 owner and viewer', () {
      final o = TripMembers.fromJson(_map('s1_members_owner'));
      expect(o.isOwner, isTrue);
      expect(o.joined.map((j) => j.last4), ['1736', '8275', '7139']);
      expect(o.joined.first.joinedAt, isNull);
      expect(o.invited.single.name, 'Neha');
      expect(o.seatsLeft, 8);
      final v = TripMembers.fromJson(_map('s1_members_viewer'));
      expect(v.isOwner, isFalse);
      expect(v.invited, isEmpty);
    });

    test('S2 S12 S16 and the trip sharing block', () {
      final i = InviteResult.fromJson(_map('s2_invite_result'));
      expect(i.invitedCount, 1);
      expect(i.results.last.memberId, isNull);
      expect(RemoveResult.fromJson(_map('s12_remove')).sharesExpenses, 6);
      expect(BuddyJson.integer(_map('s16_expense_count')['count']), 6);
      final block = TripSharingBlock.fromJson(BuddyJson.map(_map('trip_dto_sharing')['sharing']));
      expect(block.isShared, isTrue);
      expect(block.firstTravellers.map((t) => t.initial), ['R', 'A', 'P']);
      expect(block.expenses.spent, 32300);
      expect(TripSharingBlock.fromJson(block.toJson()).expenses.myShare, 11618);
    });

    test('open payments of a refused trip delete', () {
      final lines = OpenPaymentLine.fromRefusal({
        'openPayments': [
          {
            'from': {'userId': _aman, 'name': 'Aman', 'last4': '8275', 'initial': 'A', 'isMe': false, 'status': 'Joined'},
            'to': {'userId': _rahul, 'name': 'Rahul', 'last4': '1736', 'initial': 'R', 'isMe': true, 'status': 'Owner'},
            'amount': 11816,
            'state': 'SaidPaid',
          },
        ],
      });
      expect(lines.single.from.name, 'Aman');
      expect(lines.single.state, 'SaidPaid');
    });
  });

  group('expenses', () {
    test('E1 owner, viewer, former, empty', () {
      final o = ExpenseList.fromJson(_map('e1_expenses_owner'));
      expect(o.isOwner, isTrue);
      expect(o.totals.spent, 32300);
      expect(o.items.length, 6);
      expect(o.items.first.dayNumber, 4);
      expect(o.days.first.date, DateTime(2026, 5, 19));
      expect(o.links.map((l) => l.kind), ['Stay', 'Taxi']);
      expect(o.items[1].edited, isTrue);
      expect(o.travellers.first.isMe, isTrue);
      expect(ExpenseList.fromJson(_map('e1_expenses_viewer')).role, 'Viewer');
      expect(ExpenseList.fromJson(_map('e1_expenses_former')).isFormer, isTrue);
      final e = ExpenseList.fromJson(_map('e1_expenses_empty'));
      expect(e.isEmpty, isTrue);
      expect(e.suggestions.single.amount, 8000);
      final round = ExpenseList.fromJson(jsonDecode(jsonEncode(o.toJson())) as Map<String, dynamic>);
      expect(round.toJson(), o.toJson());
    });

    test('E1 late prompt', () {
      final p = LatePrompt.fromJson({
        'userId': '33333333-3333-4333-8333-333333333333',
        'name': 'Priya',
        'joinedAt': '2026-05-18T05:00:00Z',
        'count': 1,
        'total': 8000,
        'items': [
          {
            'expenseId': 'e1',
            'title': 'Snow View Hotel, 3 nights',
            'dayNumber': 1,
            'amount': 8000,
            'paidByUserId': _rahul,
            'version': 1,
            'shares': [
              {'userId': _rahul, 'share': 4000},
              {'userId': _aman, 'share': 4000},
            ],
          },
        ],
      });
      expect(p.items.single.shares.length, 2);
      expect(p.items.single.version, 1);
    });

    test('E2 request matches the sample both ways', () {
      final raw = _map('e2_put_request');
      final req = ExpenseWriteRequest.fromJson(raw);
      expect(req.isCreate, isTrue);
      expect(req.toJson(), raw);
      expect(req.copyWith(paymentsAcknowledged: true, opId: 'o2').toJson()['opId'], 'o2');
    });

    test('E2 response, E4 detail, E7 share with', () {
      final r = ExpenseWriteResponse.fromJson(_map('e2_put_response'));
      expect(r.created, isTrue);
      expect(r.expense.shareOf(_rahul), 6168);
      expect(r.expense.link!.label, 'Taxi, Suresh (Dzire)');
      final d = ExpenseDetailPage.fromJson(_map('e4_expense_detail'));
      expect(d.history.first.changes.single.oldValue, 19200);
      expect(d.person(_aman)!.last4, '8275');
      expect(d.canEdit, isTrue);
      final raw = _map('e7_share_with_request');
      expect(ShareWithRequest.fromJson(raw).toJson(), raw);
      final s = ShareWithResponse.fromJson(_map('e7_share_with_response'));
      expect(s.expenses.single.splitMode, SplitMode.chosen);
      expect(s.notified.length, 2);
    });

    test('unknown enum text falls back', () {
      expect(ExpenseCategory.of('Spa'), ExpenseCategory.other);
      expect(SplitMode.of(null), SplitMode.all);
      expect(PaymentState.of('Withdrawn'), PaymentState.open);
    });
  });

  group('ledger', () {
    test('E8 every sample', () {
      for (final name in ['e8_balances_owner', 'e8_balances_viewer', 'e8_balances_said_paid', 'e8_balances_reopened', 'e8_balances_viewer_receiver']) {
        final b = TripBalances.fromJson(_map(name));
        expect(b.tripId, _trip, reason: name);
        expect(b.people, isNotEmpty, reason: name);
        expect(b.payments, isNotEmpty, reason: name);
      }
      final re = TripBalances.fromJson(_map('e8_balances_reopened'));
      expect(re.reopened!.expenseTitle, 'Taxi, Suresh (Dzire), full trip');
      expect(re.payments[1].paymentId, isNull);
      expect(re.payments[1].afterEdit, isTrue);
      expect(re.payments.first.isReceived, isTrue);
      expect(re.person(_aman)!.name, 'Aman');
    });

    test('E9 E10 E19 E17', () {
      final said = PaymentWriteResponse.fromJson(_map('e9_said_paid_response'));
      expect(said.payment!.isSaidPaid, isTrue);
      expect(said.payment!.canWithdraw, isTrue);
      expect(PaymentWriteResponse.fromJson(_map('e10_received')).balancesVersion, greaterThan(0));
      final nr = PaymentWriteResponse.fromJson(_map('e19_not_received'));
      expect(nr.payment!.afterNotReceivedAt, DateTime.utc(2026, 5, 20, 7));
      expect(PaymentWriteResponse.fromJson({'payment': null, 'balancesVersion': 3}).payment, isNull);
      final s = ExpenseSummary.fromJson(_map('e17_summary'));
      expect(s.total, 32300);
      expect(s.dayTotal(3), 20000);
      expect(s.linkTotal('Taxi', 'd0000000-0000-4000-8000-000000000002'), 18500);
      expect(s.byCategory.first.category, 'Taxi');
    });
  });

  group('notices', () {
    test('N1 has one row of every stored kind', () {
      final p = NoticePage.fromJson(_map('n1_notices'));
      final kinds = p.items.map((n) => n.kind).toSet();
      expect(kinds.every(NoticeKinds.known), isTrue);
      expect(kinds, containsAll([NoticeKinds.friendRequest, NoticeKinds.planInvite, NoticeKinds.memberRemoved, NoticeKinds.planDeleted]));
      expect(p.unread, 5);
      final deleted = p.items.firstWhere((n) => n.kind == NoticeKinds.planDeleted);
      expect(deleted.tripTitle, isNull);
      expect(deleted.args['deletedTripId'], isNotNull);
      expect(p.items.first.markedRead().isRead, isTrue);
      expect(Notice.fromJson({'kind': 'Future'}).isKnown, isFalse);
    });

    test('unread count, with and without total', () {
      final u = UnreadCount.fromJson(_map('n_unread_count'));
      expect(u.total, 5);
      expect(UnreadCount.fromJson({'count': 2}).total, 2);
    });
  });

  const deletedTypes = ['AlreadyBuddies', 'TryLater', 'WaitingLimit', 'BuddyLimit', 'BuddyRequestsOnHold', 'NoPlaces', 'TripLimitReached'];

  test('every error type of errors.json is a BuddyErrorTypes const and none is a deleted type', () {
    final types = [for (final e in _raw('errors') as List) BuddyJson.map(BuddyJson.map(e)['error'])['type']];
    final missing = types.where((t) => !BuddyErrorTypes.all.contains(t)).toSet();
    expect(missing, isEmpty);
    expect(types.where(deletedTypes.contains).toSet(), isEmpty);
  });

  test('deleted wire types are not in BuddyErrorTypes.all', () {
    for (final t in deletedTypes) {
      expect(BuddyErrorTypes.all, isNot(contains(t)), reason: t);
    }
  });
}
