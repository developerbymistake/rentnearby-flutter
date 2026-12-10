import '../../../config/app_routes.dart';
import '../../friends/models/friend_models.dart';
import '../../outings/models/outing_inbox_models.dart';
import '../../outings/outing_route_names.dart';
import '../shared/buddy_format.dart';
import '../shared/buddy_look.dart';
import 'models/notice_models.dart';
import 'notice_strings.dart';

enum NoticeTone { teal, indigo, rose }

class NoticeView {
  const NoticeView({
    required this.title,
    required this.body,
    required this.tag,
    required this.art,
    required this.tone,
    required this.route,
    required this.args,
    this.social = false,
    this.actorName,
    this.actorPhotoUrl,
    this.actorSeed = '',
    this.place,
  });

  final String title;
  final String body;
  final String tag;
  final String art;
  final NoticeTone tone;
  final String? route;
  final Map<String, dynamic> args;
  // Social rows: avatar + one line (title) + grey preview (body), no buttons.
  final bool social;
  final String? actorName;
  final String? actorPhotoUrl;
  final String actorSeed;
  // Social rows: the trip city, shown bold in the line like the actor name.
  final String? place;
}

abstract final class NoticeCopy {
  /// Rows of the plain owner-role list (`GET /notifications/notices` without a tab).
  static NoticeView? of(Notice n) {
    final actor = _text(n.actorName) ?? NoticeStrings.someone;
    final trip = _text(n.tripTitle) ?? NoticeStrings.yourTrip;
    final amount = n.amount;
    final many = n.count > 1;
    final item = _text(n.refTitle);
    final tripArgs = <String, dynamic>{'tripId': ?n.tripId};
    switch (n.kind) {
      case NoticeKinds.paymentSaidPaid:
        return NoticeView(
          title: NoticeStrings.saidPaidTitle(actor),
          body: many
              ? NoticeStrings.saidPaidMany(n.count, trip)
              : amount == null
                  ? NoticeStrings.saidPaidNoAmount(trip)
                  : NoticeStrings.saidPaidOne(BuddyFormat.rupees(amount), trip),
          tag: NoticeStrings.tagExpenses,
          art: BuddyArt.moneyBag,
          tone: NoticeTone.rose,
          route: AppRoutes.tripExpenses,
          args: {...tripArgs, 'tab': 'balances'},
        );
      case NoticeKinds.settleReminder:
        return _money(NoticeStrings.settleTitle, amount == null ? NoticeStrings.moneyNoAmount(trip) : NoticeStrings.settleBody(actor, BuddyFormat.rupees(amount)), tripArgs);
      case NoticeKinds.paymentNotReceived:
        return _money(
            NoticeStrings.notReceivedTitle, amount == null ? NoticeStrings.moneyNoAmount(trip) : NoticeStrings.notReceivedBody(actor, BuddyFormat.rupees(amount)), tripArgs);
      case NoticeKinds.expensesChanged:
        return _money(NoticeStrings.expensesTitle, many ? NoticeStrings.expensesMany(n.count, trip) : NoticeStrings.expensesOne(actor, trip), tripArgs);
      case NoticeKinds.expenseAdded:
        return _money(
          NoticeStrings.expenseAddedTitle,
          amount == null ? NoticeStrings.expenseAddedNoAmount(trip) : NoticeStrings.expenseAddedShare(item, BuddyFormat.rupees(amount)),
          tripArgs,
          BuddyArt.taxi,
        );
      case NoticeKinds.shareChanged:
        return _money(
          NoticeStrings.shareChangedTitle,
          amount == null ? NoticeStrings.shareChangedNoAmount(trip) : NoticeStrings.shareChangedNow(item, BuddyFormat.rupees(amount)),
          tripArgs,
          BuddyArt.hotel,
        );
    }
    if (!NoticeKinds.known(n.kind)) return null;
    // This list carries the waiting count in `count`, not in `amount`.
    if (n.kind == NoticeKinds.expenseRequests) {
      return ofRow(NoticeRow(id: n.id, kind: n.kind, tripId: n.tripId, tripTitle: n.tripTitle, count: n.count), actorName: n.actorName);
    }
    return ofRow(NoticeRow(id: n.id, kind: n.kind, tripId: n.tripId, tripTitle: n.tripTitle, placeName: n.tripCity, createdAt: n.updatedAt ?? n.createdAt, read: n.isRead, count: n.amount), actorName: n.actorName, actorPhotoUrl: n.actorPhotoUrl, actorId: n.actorUserId);
  }

  /// Rows of the traveller tabs (`NoticeRowDto`, frames N1 / N1c and COPY_FOR_OWNER section 11). `tripTitle == null` means the
  /// reader can no longer see the outing: the row says "a plan" and opens nothing (`FriendPosted` still opens the page).
  static NoticeView? ofRow(NoticeRow n, {String? actorName, String? actorPhotoUrl, String? actorId}) {
    final a = n.actor;
    final fullName = _text(a?.name) ?? _text(actorName);
    final first = fullName == null ? NoticeStrings.someone : fullName.split(RegExp(r'\s+')).first;
    final photo = a?.photoUrl ?? actorPhotoUrl;
    final seed = a?.userId ?? actorId ?? n.id;
    final title = _text(n.tripTitle);
    final visible = title != null && n.tripId != null;
    final t = title ?? NoticeStrings.aKind(n.tripKind);
    final page = visible ? <String, dynamic>{'tripId': n.tripId} : const <String, dynamic>{};
    final pageRoute = visible ? OutingRouteNames.page : null;
    NoticeView person(String line, String body, String? route, Map<String, dynamic> args) => NoticeView(
          title: line,
          body: body,
          tag: NoticeStrings.tagFriends,
          art: BuddyArt.panda,
          tone: NoticeTone.teal,
          route: route,
          args: args,
          social: true,
          actorName: fullName,
          actorPhotoUrl: photo,
          actorSeed: seed,
        );
    NoticeView plan(String line, String body, String? route, Map<String, dynamic> args) => NoticeView(
          title: line,
          body: body,
          tag: NoticeStrings.tagPlan,
          art: BuddyArt.luggage,
          tone: NoticeTone.indigo,
          route: route,
          args: args,
        );
    NoticeView? counted(String line, String Function(int) body, String route, Map<String, dynamic> args) {
      final c = n.count;
      if (c == null || c < 1) return null;
      return NoticeView(title: line, body: body(c), tag: NoticeStrings.tagFriends, art: BuddyArt.panda, tone: NoticeTone.teal, route: route, args: args);
    }

    final userArgs = <String, dynamic>{'userId': ?(a?.userId ?? actorId)};
    final mine = <String, dynamic>{OutingRouteArgs.kind: ?n.tripKind};
    switch (n.kind) {
      case NoticeKinds.friendRequest:
        return person(NoticeStrings.friendRequestRow(first), NoticeStrings.friendRequestLine, OutingRouteNames.friendRequests, const {});
      case NoticeKinds.profileViewsDaily:
        return counted(NoticeStrings.profileViewsTitle, NoticeStrings.profileViewsBody, OutingRouteNames.profileViews, const {});
      case NoticeKinds.friendReqWaiting:
        return counted(NoticeStrings.friendsWaitingTitle, NoticeStrings.friendsWaitingBody, OutingRouteNames.friendRequests,
            {OutingRouteArgs.tab: FriendRequestBox.received.wire});
      case NoticeKinds.joinSeatsFull:
        final named = title ??
            switch (n.tripKind) {
              'event' => NoticeStrings.anEventStart,
              'ride' => NoticeStrings.aRideStart,
              _ => NoticeStrings.aPlanStart,
            };
        return plan(NoticeStrings.seatsFullTitle, NoticeStrings.seatsFullBody(named), pageRoute, page);
      case NoticeKinds.friendAccepted:
        return person(NoticeStrings.friendAcceptedRow(first), NoticeStrings.friendAcceptedLine, userArgs.isEmpty ? null : AppRoutes.traveller, userArgs);
      case NoticeKinds.joinRequest:
        return person(NoticeStrings.joinRequestRow(first, t), NoticeStrings.joinRequestLine, pageRoute, visible ? {...page, 'openRequests': true} : page);
      case NoticeKinds.planInvite:
        return person(NoticeStrings.planInviteRow(first, t), NoticeStrings.planInviteLine, pageRoute, page);
      case NoticeKinds.planJoined:
      case NoticeKinds.friendJoined:
        return person(NoticeStrings.joinedRow(first, t), NoticeStrings.goingNowLine, pageRoute, page);
      case NoticeKinds.linkJoined:
        return person(NoticeStrings.linkJoinedRow(first, t), NoticeStrings.goingNowLine, pageRoute, page);
      case NoticeKinds.joinAccepted:
        return plan(NoticeStrings.joinAcceptedRow(t), NoticeStrings.joinAcceptedLine, pageRoute, page);
      case NoticeKinds.joinDeclined:
        return plan(NoticeStrings.joinDeclinedRow, NoticeStrings.joinDeclinedLine(t), OutingRouteNames.feed, const {});
      case NoticeKinds.memberRemoved:
        return plan(NoticeStrings.removedRow(t), NoticeStrings.removedLine, OutingRouteNames.feed, const {});
      case NoticeKinds.planUpdated:
        return plan(NoticeStrings.updatedRow(t), NoticeStrings.updatedLine, pageRoute, page);
      case NoticeKinds.planDeleted:
        return plan(NoticeStrings.cancelledRow(t), NoticeStrings.cancelledLine, OutingRouteNames.myOutings, mine);
      case NoticeKinds.planHidden:
        return plan(NoticeStrings.hiddenRow, NoticeStrings.hiddenLine, OutingRouteNames.myOutings, mine);
      case NoticeKinds.nearbyPosted:
        return person(NoticeStrings.nearbyRow(first), NoticeStrings.nearbyLine, pageRoute ?? OutingRouteNames.feed, page);
      case NoticeKinds.friendPosted:
        final target = <String, dynamic>{'tripId': ?n.tripId};
        final route = n.tripId == null ? null : OutingRouteNames.page;
        return switch (n.tripKind) {
          'event' => person(NoticeStrings.friendEventRow(first), NoticeStrings.friendEventLine(first, title), route, target),
          'ride' => person(NoticeStrings.friendRideRow(first), NoticeStrings.friendRideLine(first, _text(n.placeName)), route, target),
          _ => person(NoticeStrings.friendTripRow(first), NoticeStrings.friendTripLine(first, _text(n.placeName)), route, target),
        };
      case NoticeKinds.planLimitsChanged:
        return plan(NoticeStrings.lockedRow, NoticeStrings.lockedLine, OutingRouteNames.myOutings, mine);
      case NoticeKinds.plansStarting:
        return plan(title == null ? NoticeStrings.startsRow : title, NoticeStrings.startsLine, pageRoute, page);
      case NoticeKinds.expenseRequests:
        final count = n.count ?? 1;
        return NoticeView(
          title: NoticeStrings.requestsTitle(fullName?.split(RegExp(r'\s+')).first, count < 1 ? 1 : count),
          body: NoticeStrings.requestsBody(t),
          tag: NoticeStrings.tagExpenses,
          art: BuddyArt.moneyBag,
          tone: NoticeTone.rose,
          route: visible ? AppRoutes.tripExpenseRequests : null,
          args: page,
        );
      case NoticeKinds.paymentSaidPaid:
      case NoticeKinds.settleReminder:
      case NoticeKinds.paymentNotReceived:
      case NoticeKinds.expensesChanged:
      case NoticeKinds.expenseAdded:
      case NoticeKinds.shareChanged:
        return _money(NoticeStrings.expensesRow, NoticeStrings.expensesLine, page);
    }
    return null;
  }

  static NoticeView _money(String title, String body, Map<String, dynamic> args, [String art = BuddyArt.moneyBag]) => NoticeView(
        title: title,
        body: body,
        tag: NoticeStrings.tagExpenses,
        art: art,
        tone: NoticeTone.rose,
        route: args.isEmpty ? null : AppRoutes.tripExpenses,
        args: args,
      );

  static String? _text(String? s) {
    final t = s?.trim();
    return t == null || t.isEmpty ? null : t;
  }
}
