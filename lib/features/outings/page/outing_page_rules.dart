import '../../buddy/shared/buddy_format.dart';
import '../../rides/page/ride_page_rules.dart';
import '../../rides/ride_strings.dart';
import '../models/outing_models.dart';
import '../outing_strings.dart';
import 'outing_page_strings.dart';

enum ArrangeTarget { stayFlow, taxiFlow, findStay, findTaxi }

class ArrangeRow {
  const ArrangeRow({required this.stay, required this.line, required this.pill, required this.target});

  final bool stay;
  final String line;
  final String pill;
  final ArrangeTarget target;
}

abstract final class ArrangeRules {
  static const showDays = 15;

  static bool shown(OutingPage p, {DateTime? now}) {
    if (p.card.isCompleted) return false;
    final member = p.viewer.role == OutingViewerRole.member;
    if (!p.isOwner && !member) return false;
    final a = p.member?.arrange;
    // An older server or a saved copy has no flag: the owner keeps the card, a member never had it.
    final shown = a?.show;
    if (shown != null) return shown;
    if (p.card.isRide) return p.isOwner && RidePageRules.stayShown(p.card, today: now);
    final when = p.card.when;
    if (!p.card.isEvent && when is OutingRough && when.windowUntil != null) {
      final today = now ?? DateTime.now();
      final from = when.windowUntil!.subtract(const Duration(days: showDays));
      return p.isOwner && !DateTime(today.year, today.month, today.day).isBefore(DateTime(from.year, from.month, from.day));
    }
    return p.isOwner;
  }

  static List<ArrangeRow> rows(OutingPage p, {required bool staysOn, required bool taxiOn}) {
    final city = p.card.city.name;
    final event = p.card.isEvent;
    final ride = p.card.isRide;
    final owner = p.isOwner;
    final request = !ride && owner && (p.member?.arrange?.canRequestTaxi ?? true);
    return [
      if (!event && (owner || staysOn))
        ArrangeRow(
          stay: true,
          line: ride ? RideStrings.staysIn(city) : OutingStrings.staysIn(city),
          pill: OutingStrings.find,
          target: owner ? ArrangeTarget.stayFlow : ArrangeTarget.findStay,
        ),
      if (!ride && (request || taxiOn))
        ArrangeRow(
          stay: false,
          line: !owner ? OutingPageStrings.callDriver : (event ? OutingStrings.rideToEvent : OutingStrings.taxiLine),
          pill: request ? OutingStrings.request : OutingStrings.find,
          target: request ? ArrangeTarget.taxiFlow : ArrangeTarget.findTaxi,
        ),
    ];
  }
}

enum MoneyTarget { expenses, settleUp, summary }

class EndedMoneyView {
  const EndedMoneyView({required this.line, required this.pill, required this.target});

  final String line;
  final String pill;
  final MoneyTarget target;

  static EndedMoneyView of(OutingMoney m) {
    final amount = BuddyFormat.rupees(m.amount);
    EndedMoneyView open(String line, {String pill = OutingPageStrings.settleUp}) => EndedMoneyView(
          line: line,
          pill: m.frozen ? OutingPageStrings.view : pill,
          target: m.frozen ? MoneyTarget.summary : MoneyTarget.settleUp,
        );
    switch (m.state) {
      case OutingMoneyState.owe:
        return open(OutingPageStrings.youOwe(m.name, amount));
      case OutingMoneyState.confirm:
        return open(OutingPageStrings.confirmPayments, pill: OutingPageStrings.view);
      case OutingMoneyState.owed:
        return open(OutingPageStrings.owesYou(m.name, m.people, amount));
      case OutingMoneyState.waiting:
        return const EndedMoneyView(line: OutingPageStrings.waitingConfirm, pill: OutingPageStrings.summary, target: MoneyTarget.summary);
      case OutingMoneyState.settled:
        return const EndedMoneyView(line: OutingPageStrings.allSettled, pill: OutingPageStrings.summary, target: MoneyTarget.summary);
      case OutingMoneyState.none:
        return EndedMoneyView(
          line: OutingPageStrings.noExpenses,
          pill: m.canAdd && !m.frozen ? OutingStrings.add : OutingPageStrings.view,
          target: MoneyTarget.expenses,
        );
    }
  }
}
