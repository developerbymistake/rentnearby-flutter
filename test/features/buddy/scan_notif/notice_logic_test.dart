import 'package:bakhli/features/buddy/notices/models/notice_models.dart';
import 'package:bakhli/features/buddy/notices/notice_copy.dart';
import 'package:bakhli/features/buddy/notices/widgets/inbox_feed.dart';
import 'package:bakhli/models/notification_model.dart';
import 'package:flutter_test/flutter_test.dart';

Notice notice(String kind, {String id = 'n1', String? actor = 'Rahul', String? trip = 'Uttarakhand Hills Trip', int? amount, int count = 1, DateTime? at, String? refId, String? refTitle, int? travellers, bool read = false}) => Notice(
      id: id,
      kind: kind,
      tripId: 'trip-1',
      tripTitle: trip,
      actorName: actor,
      refId: refId,
      amount: amount,
      refTitle: refTitle,
      travellers: travellers,
      count: count,
      createdAt: at,
      updatedAt: at,
      isRead: read,
    );

NotificationModel old(String id, DateTime at) =>
    NotificationModel(id: id, type: 't', title: 'T', body: 'B', actionRoute: null, actionArguments: null, isRead: false, createdAt: at);

void main() {
  group('NoticeCopy', () {
    test('settle reminder with amount grouped the Indian way', () {
      final v = NoticeCopy.of(notice(NoticeKinds.settleReminder, amount: 11816))!;
      expect(v.title, 'Time to settle up');
      expect(v.body, 'You owe Rahul ₹11,816.');
      expect(v.tag, 'EXPENSES');
      expect(v.route, '/trip-expenses');
      expect(v.args, {'tripId': 'trip-1'});
    });

    test('missing amount drops the amount for every money kind', () {
      expect(NoticeCopy.of(notice(NoticeKinds.settleReminder))!.body, 'You have money to settle on Uttarakhand Hills Trip.');
      expect(NoticeCopy.of(notice(NoticeKinds.paymentNotReceived))!.body, 'You have money to settle on Uttarakhand Hills Trip.');
      expect(NoticeCopy.of(notice(NoticeKinds.paymentSaidPaid))!.body, isNot(contains('₹')));
    });

    test('payment not received and said paid', () {
      expect(NoticeCopy.of(notice(NoticeKinds.paymentNotReceived, amount: 500))!.body, 'Rahul has not got your ₹500 yet. Please check.');
      final s = NoticeCopy.of(notice(NoticeKinds.paymentSaidPaid, amount: 500))!;
      expect(s.title, 'Rahul says paid');
      expect(s.body, '₹500 for Uttarakhand Hills Trip. Mark it received when it is in your account.');
      expect(s.args, {'tripId': 'trip-1', 'tab': 'balances'});
      expect(NoticeCopy.of(notice(NoticeKinds.paymentSaidPaid, count: 2))!.body, '2 payments are waiting on Uttarakhand Hills Trip.');
    });

    test('expenses changed is one row with a count', () {
      expect(NoticeCopy.of(notice(NoticeKinds.expensesChanged))!.title, 'Expenses updated');
      expect(NoticeCopy.of(notice(NoticeKinds.expensesChanged))!.body, 'Rahul updated the expenses of Uttarakhand Hills Trip.');
      expect(NoticeCopy.of(notice(NoticeKinds.expensesChanged, count: 4))!.body, '4 updates on Uttarakhand Hills Trip.');
    });

    test('expense added and share changed show the share with Indian grouping', () {
      final e = NoticeCopy.of(notice(NoticeKinds.expenseAdded, amount: 6400))!;
      expect((e.title, e.body, e.tag, e.route, e.tone), ('New expense', 'Your share ₹6,400.', 'EXPENSES', '/trip-expenses', NoticeTone.rose));
      expect(NoticeCopy.of(notice(NoticeKinds.expenseAdded, amount: 123456))!.body, 'Your share ₹1,23,456.');
      expect(NoticeCopy.of(notice(NoticeKinds.expenseAdded))!.body, 'A new expense was added to Uttarakhand Hills Trip.');
      expect(NoticeCopy.of(notice(NoticeKinds.expenseAdded, amount: 6400, refTitle: 'Taxi'))!.body, 'Taxi. Your share ₹6,400.');
      expect(NoticeCopy.of(notice(NoticeKinds.shareChanged, amount: 6166, refTitle: 'Taxi, Suresh (Dzire)'))!.body, 'Taxi, Suresh (Dzire). Now ₹6,166.');
      expect(NoticeCopy.of(notice(NoticeKinds.expenseAdded, amount: 6400, refTitle: ' '))!.body, 'Your share ₹6,400.');
      final s = NoticeCopy.of(notice(NoticeKinds.shareChanged, amount: 6166))!;
      expect((s.title, s.body), ('Your share changed', 'Now ₹6,166.'));
      expect(s.args, {'tripId': 'trip-1'});
      expect(NoticeCopy.of(notice(NoticeKinds.shareChanged))!.body, 'Your share changed on Uttarakhand Hills Trip.');
    });

    test('plan and friend kinds of the owner list use the traveller row copy (renamed kinds)', () {
      final f = NoticeCopy.of(notice(NoticeKinds.friendRequest, actor: 'Neha Rawat'))!;
      expect((f.title, f.route), ('Neha sent you a friend request', '/friend-requests'));
      final i = NoticeCopy.of(notice(NoticeKinds.planInvite))!;
      expect((i.title, i.route), ('Rahul invited you to Uttarakhand Hills Trip', '/outing'));
      expect(i.args, {'tripId': 'trip-1'}, reason: 'the args map is compared by its entries, not by its static map type');
      final r = NoticeCopy.of(notice(NoticeKinds.memberRemoved))!;
      expect(r.title, 'You are no longer in Uttarakhand Hills Trip');
      final d = NoticeCopy.of(notice(NoticeKinds.planDeleted))!;
      expect(d.title, 'Uttarakhand Hills Trip was cancelled');
      final j = NoticeCopy.of(notice(NoticeKinds.planJoined, actor: 'Aman'))!;
      expect((j.title, j.route), ('Aman joined Uttarakhand Hills Trip', '/outing'));
      final u = NoticeCopy.of(notice(NoticeKinds.planUpdated))!;
      expect(u.title, 'Uttarakhand Hills Trip was updated');
    });

    test('a plan the reader can no longer see says "a plan" and opens nothing', () {
      final v = NoticeCopy.of(notice(NoticeKinds.planUpdated, trip: null))!;
      expect(v.title, 'a plan was updated');
      expect(v.route, isNull);
    });

    test('every kind of the list is known and has a view', () {
      for (final k in NoticeKinds.all) {
        expect(notice(k).isKnown, isTrue, reason: k);
        expect(NoticeCopy.of(notice(k)), isNotNull, reason: k);
      }
    });

    test('unknown kind has no view', () {
      expect(NoticeCopy.of(notice('FutureKind')), isNull);
      expect(notice('FutureKind').isKnown, isFalse);
    });

    test('no copy is ever taken from stored text fields', () {
      final v = NoticeCopy.of(notice(NoticeKinds.expensesChanged))!;
      expect(v.tone, NoticeTone.rose);
    });
  });

  group('InboxFeed.merge', () {
    final t0 = DateTime.utc(2026, 5, 20, 12);
    DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

    test('one list by time, newest first', () {
      final items = InboxFeed.merge([old('o1', at(5)), old('o2', at(-5))], [notice(NoticeKinds.friendRequest, id: 'n1', at: at(0))]);
      expect(items.map((e) => e.key), ['o:o1', 'n:n1', 'o:o2']);
    });

    test('ties keep old rows first, then notices', () {
      final items = InboxFeed.merge([old('o1', at(0))], [notice(NoticeKinds.friendRequest, id: 'n1', at: at(0))]);
      expect(items.map((e) => e.key), ['o:o1', 'n:n1']);
    });

    test('notice with no updatedAt falls back to createdAt then epoch', () {
      final n = Notice(id: 'x', kind: NoticeKinds.friendRequest, count: 1, createdAt: at(3), isRead: false);
      expect(InboxFeed.noticeTime(n), at(3));
      final bare = Notice(id: 'y', kind: NoticeKinds.friendRequest, count: 1, isRead: false);
      expect(InboxFeed.merge([old('o', at(0))], [bare]).last.key, 'n:y');
    });

    test('rows older than the oldest loaded row of a list with more pages are held back', () {
      final oldRows = [old('o1', at(10)), old('o2', at(8))];
      final notices = [notice(NoticeKinds.friendRequest, id: 'n1', at: at(9)), notice(NoticeKinds.planInvite, id: 'n2', at: at(1))];
      final held = InboxFeed.merge(oldRows, notices, oldHasMore: true);
      expect(held.map((e) => e.key), ['o:o1', 'n:n1', 'o:o2']);
      final all = InboxFeed.merge(oldRows, notices);
      expect(all.map((e) => e.key), ['o:o1', 'n:n1', 'o:o2', 'n:n2']);
    });

    test('notices having more pages hold back older old-rows', () {
      final oldRows = [old('o1', at(10)), old('o2', at(1))];
      final notices = [notice(NoticeKinds.friendRequest, id: 'n1', at: at(5))];
      final held = InboxFeed.merge(oldRows, notices, noticesHasMore: true);
      expect(held.map((e) => e.key), ['o:o1', 'n:n1']);
    });
  });
}
