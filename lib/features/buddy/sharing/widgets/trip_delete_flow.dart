import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../buddy_navigation.dart';
import '../../ledger/models/ledger_models.dart';
import '../../shared/buddy_format.dart';
import '../../shared/buddy_look.dart';
import '../../shared/models/person_models.dart';
import '../../shared/strings_shared.dart';
import '../../shared/widgets/buddy_confirm_box.dart';
import '../models/sharing_models.dart';
import '../sharing_strings.dart';

abstract final class TripDeleteFlow {
  static List<OpenPaymentLine> openLinesOf(TripBalances b) => [
        for (final p in b.payments)
          if (p.state != 'Received')
            OpenPaymentLine(
              from: b.person(p.fromUserId) ?? _unknown(p.fromUserId),
              to: b.person(p.toUserId) ?? _unknown(p.toUserId),
              amount: p.amount,
              state: p.state,
            ),
      ];

  static MoneyPerson _unknown(String id) =>
      MoneyPerson(userId: id, name: BuddySharedStrings.someone, last4: '', initial: '', isMe: false, status: MoneyPersonStatus.joined);

  static Future<void> settleFirst(BuildContext context, String tripId, List<OpenPaymentLine> lines) async {
    final open = await BuddyConfirmBox.ask(
      context,
      art: BuddyArt.moneyBag,
      artInside: true,
      title: SharingStrings.settleFirstTitle,
      body: SharingStrings.settleFirstBody,
      cancelLabel: SharingStrings.close,
      confirmLabel: SharingStrings.openExpenses,
      confirmKind: ConfirmKind.rose,
      content: OpenPaymentsBox(lines: lines),
    );
    if (open) BuddyNavigation.openExpenses(tripId, tab: 'balances');
  }
}

class OpenPaymentsBox extends StatelessWidget {
  const OpenPaymentsBox({super.key, required this.lines});

  final List<OpenPaymentLine> lines;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('open_payments_box'),
        width: double.infinity,
        padding: DS.sym(h: 16, v: 12),
        decoration: BoxDecoration(color: BuddyLook.reasonBg, borderRadius: DS.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final l in lines)
              Text(
                SharingStrings.paysLine(BuddyFormat.moneyName(l.from), BuddyFormat.moneyName(l.to), BuddyFormat.rupees(l.amount)),
                style: Ink3D.text(13, FontWeight.w500, BuddyLook.dangerText, height: 1.5, letterSpacing: 0),
              ),
          ],
        ),
      );
}
