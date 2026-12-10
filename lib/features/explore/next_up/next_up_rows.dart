import '../../../design/design.dart';
import '../../outings/list/outing_format.dart';
import '../../trip/widgets/hub/hub_art.dart';
import 'next_up_models.dart';
import 'next_up_strings.dart';

enum NextUpRowKind { stay, taxi, requests, chat, expenses }

enum NextUpAction {
  page,
  requests,
  stayFlow,
  stayReplies,
  stayEnquiry,
  stayList,
  taxiFlow,
  taxiList,
  taxiStatus,
  taxiEnquiry,
  chat,
  expenses,
  settleUp,
  moneySummary,
  myShare,
}

class NextUpRow {
  const NextUpRow(this.kind, this.line, this.pill, this.action, {this.done = false, this.enquiryId, this.requestId});

  final NextUpRowKind kind;
  final String line;
  final String pill;
  final NextUpAction action;

  final bool done;
  final String? enquiryId;
  final String? requestId;

  String get title => switch (kind) {
        NextUpRowKind.stay => NextUpStrings.stay,
        NextUpRowKind.taxi => NextUpStrings.taxi,
        NextUpRowKind.requests => NextUpStrings.joinRequests,
        NextUpRowKind.chat => NextUpStrings.groupChat,
        NextUpRowKind.expenses => NextUpStrings.expenses,
      };

  String get art => switch (kind) {
        NextUpRowKind.stay => ListingArt.tent,
        NextUpRowKind.taxi => HubArt.yellowTaxi,
        NextUpRowKind.requests => ListingArt.clipboard,
        NextUpRowKind.chat => ListingArt.speechBalloon,
        NextUpRowKind.expenses => ListingArt.moneyBag,
      };
}

abstract final class NextUpRules {
  // A ride never has a taxi: its stay alone completes it.
  static bool isSmall(NextUpItem i) =>
      i.isOwner &&
      i.phase == NextUpPhase.upcoming &&
      (i.isRide ? (i.stay?.booked ?? false) : (i.taxi?.booked ?? false) && (i.isEvent || (i.stay?.booked ?? false))) &&
      i.joinRequests == 0;

  static String badge(NextUpItem i) {
    switch (i.phase) {
      case NextUpPhase.running:
        // A ride held for its stay is past its ride date: "Today" would sit next to yesterday.
        return i.isRide && (i.dayNumber ?? 1) > 1 ? '' : NextUpStrings.today;
      case NextUpPhase.ended:
        return NextUpStrings.settleUp;
      case NextUpPhase.upcoming:
        final n = i.daysLeft;
        return n == null ? '' : NextUpStrings.inDays(n);
    }
  }

  static String dates(NextUpItem i) {
    final at = i.eventAt?.toLocal();
    if ((i.isEvent || i.isRide) && at != null) return '${OutingFormat.day(at)} · ${OutingFormat.time(at)}';
    final start = i.startDate;
    return start == null ? '' : OutingFormat.range(start, i.endDate ?? start);
  }

  static String sub(NextUpItem i) {
    if (isSmall(i)) return i.isRide ? NextUpStrings.stayBooked : (i.isEvent ? NextUpStrings.taxiBooked : NextUpStrings.stayAndTaxiBooked);
    if (i.phase == NextUpPhase.ended) return _join([dates(i), NextUpStrings.ended]);
    final day = i.dayNumber, total = i.totalDays;
    if (i.phase == NextUpPhase.running && !i.isEvent && !i.isRide && day != null && total != null) return NextUpStrings.dayOf(day, total);
    return _join([if (!i.isOwner) NextUpStrings.youJoined, dates(i)]);
  }

  static String _join(List<String> parts) => parts.where((p) => p.isNotEmpty).join(' · ');

  static List<NextUpRow> rows(NextUpItem i, {required bool staysOn, required bool taxiOn}) {
    if (i.phase == NextUpPhase.ended) {
      final m = i.money;
      return [if (m != null && m.state.open) _money(m, former: i.former)];
    }
    final stay = !i.isEvent && staysOn ? (i.isOwner ? _ownerStay(i.stay) : _ownStay) : null;
    final taxi = taxiOn && !i.isRide ? (i.isOwner ? _ownerTaxi(i) : _ownTaxi) : null;
    final chat = NextUpRow(NextUpRowKind.chat, NextUpStrings.going(i.goingCount), NextUpStrings.open, NextUpAction.chat);
    final booked = [if (stay != null && stay.done) stay, if (taxi != null && taxi.done) taxi];
    if (isSmall(i)) return [...booked, chat];
    if (i.phase == NextUpPhase.running) {
      if (i.isEvent) return [?taxi, chat];
      return i.isOwner ? [_ownerSpend, chat, ...booked] : [chat, _memberSpend];
    }
    if (i.isOwner) {
      return [
        ?stay,
        ?taxi,
        if (i.joinRequests > 0) NextUpRow(NextUpRowKind.requests, NextUpStrings.waiting(i.joinRequests), NextUpStrings.review, NextUpAction.requests),
      ];
    }
    return [?stay, ?taxi, chat];
  }

  static const NextUpRow _ownStay = NextUpRow(NextUpRowKind.stay, NextUpStrings.ownRoom, NextUpStrings.find, NextUpAction.stayList);
  static const NextUpRow _ownTaxi = NextUpRow(NextUpRowKind.taxi, NextUpStrings.ownRide, NextUpStrings.find, NextUpAction.taxiList);
  static const NextUpRow _ownerSpend = NextUpRow(NextUpRowKind.expenses, NextUpStrings.addSpend, NextUpStrings.add, NextUpAction.expenses);
  static const NextUpRow _memberSpend = NextUpRow(NextUpRowKind.expenses, NextUpStrings.seeShare, NextUpStrings.view, NextUpAction.expenses);

  static String _waitLine(NextUpPartState s) => s == NextUpPartState.offered ? NextUpStrings.replyReceived : NextUpStrings.waitingReply;

  static NextUpRow _ownerStay(NextUpPart? p) {
    if (p == null || p.state == NextUpPartState.none) {
      return const NextUpRow(NextUpRowKind.stay, NextUpStrings.notPicked, NextUpStrings.find, NextUpAction.stayFlow);
    }
    if (p.booked) {
      return NextUpRow(NextUpRowKind.stay, NextUpStrings.bookedBy(p.name), NextUpStrings.booked, NextUpAction.stayEnquiry,
          done: true, enquiryId: p.enquiryId);
    }
    return NextUpRow(NextUpRowKind.stay, _waitLine(p.state), NextUpStrings.view, NextUpAction.stayReplies, enquiryId: p.enquiryId);
  }

  static NextUpRow _ownerTaxi(NextUpItem i) {
    final p = i.taxi;
    if (p == null || p.state == NextUpPartState.none) {
      return i.canRequestTaxi
          ? const NextUpRow(NextUpRowKind.taxi, NextUpStrings.notPicked, NextUpStrings.request, NextUpAction.taxiFlow)
          : const NextUpRow(NextUpRowKind.taxi, NextUpStrings.notPicked, NextUpStrings.find, NextUpAction.taxiList);
    }
    final byRequest = p.source == 'request' && p.requestId != null;
    return NextUpRow(
      NextUpRowKind.taxi,
      p.booked ? NextUpStrings.bookedBy(p.name) : _waitLine(p.state),
      p.booked ? NextUpStrings.booked : NextUpStrings.view,
      byRequest ? NextUpAction.taxiStatus : NextUpAction.taxiEnquiry,
      done: p.booked,
      enquiryId: p.enquiryId,
      requestId: p.requestId,
    );
  }

  static NextUpRow _money(NextUpMoney m, {required bool former}) {
    final to = former ? NextUpAction.myShare : (m.frozen ? NextUpAction.moneySummary : NextUpAction.settleUp);
    return switch (m.state) {
      NextUpMoneyState.owe =>
        NextUpRow(NextUpRowKind.expenses, NextUpStrings.youOwe(m.name, m.amount), m.frozen ? NextUpStrings.view : NextUpStrings.settleUp, to),
      NextUpMoneyState.confirm => NextUpRow(NextUpRowKind.expenses, NextUpStrings.confirmPayments, NextUpStrings.view, to),
      _ => NextUpRow(NextUpRowKind.expenses, NextUpStrings.owesYou(m.name, m.people, m.amount), NextUpStrings.view, to),
    };
  }
}
