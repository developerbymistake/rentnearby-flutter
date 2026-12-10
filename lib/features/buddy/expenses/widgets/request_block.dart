import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../shared/buddy_look.dart';
import '../../shared/widgets/buddy_badge.dart';
import '../../shared/widgets/small_pill.dart';
import '../expense_strings.dart';
import '../models/expense_models.dart';
import '../models/expense_request_models.dart';
import 'expense_row.dart';

class ExpenseRequestBlock extends StatelessWidget {
  const ExpenseRequestBlock({
    super.key,
    required this.requests,
    required this.isOwner,
    required this.ownerName,
    this.busy = const {},
    this.onAccept,
    this.onReject,
    this.onWithdraw,
    this.onRemove,
  });

  static Key acceptKey(String id) => ValueKey('request_accept_$id');
  static Key rejectKey(String id) => ValueKey('request_reject_$id');
  static Key withdrawKey(String id) => ValueKey('request_withdraw_$id');

  final List<ExpenseRequest> requests;
  final bool isOwner;
  final String ownerName;
  final Set<String> busy;
  final ValueChanged<ExpenseRequest>? onAccept;
  final ValueChanged<ExpenseRequest>? onReject;
  final ValueChanged<ExpenseRequest>? onWithdraw;
  final ValueChanged<ExpenseRequest>? onRemove;

  @override
  Widget build(BuildContext context) => PlainCard(
        margin: DS.insets(l: 18, t: 14, r: 18, b: 12),
        padding: EdgeInsets.zero,
        clip: true,
        child: Column(
          children: [
            for (var i = 0; i < requests.length; i++) _row(requests[i], i == 0),
          ],
        ),
      );

  Widget _row(ExpenseRequest r, bool first) => ExpenseRow(
        item: ExpenseItem(
          id: r.id,
          title: r.title,
          category: r.category,
          amount: r.amount,
          dayNumber: r.dayNumber,
          paidByUserId: r.requesterId,
          sharedBy: r.sharedBy,
          myShare: 0,
          version: 1,
          edited: false,
        ),
        first: first,
        payerLabel: '',
        line: isOwner
            ? ExpenseStrings.ownerRequestLine(ExpenseStrings.firstName(r.requesterName), r.dayNumber, r.sharedBy)
            : ExpenseStrings.memberRequestLine(r.dayNumber, r.sharedBy),
        shareText: ExpenseStrings.notInTotal,
        onTap: r.isRejected && !isOwner && onRemove != null ? () => onRemove!(r) : null,
        extras: _extras(r),
      );

  Widget _extras(ExpenseRequest r) {
    final rejected = r.isRejected;
    final reason = r.reason;
    final match = r.duplicate;
    final badges = [
      if (rejected)
        const BuddyBadge(ExpenseStrings.notAccepted, tone: BuddyBadgeTone.danger)
      else if (!isOwner)
        BuddyBadge(ExpenseStrings.waitingFor(ownerName), tone: BuddyBadgeTone.pending),
      if (r.possibleDuplicate && !rejected) const BuddyBadge(ExpenseStrings.possibleDuplicate, tone: BuddyBadgeTone.pending),
    ];
    final working = busy.contains(r.id);
    return Padding(
      padding: DS.insets(l: 50),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (badges.isNotEmpty) Padding(padding: DS.insets(t: 6), child: Wrap(spacing: DS.s(6), runSpacing: DS.s(4), children: badges)),
          if (isOwner && match != null)
            Padding(
              padding: DS.insets(t: 4),
              child: Text(ExpenseStrings.looksLike(match.title, match.amount, match.dayNumber),
                  style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, height: 1.35, letterSpacing: 0)),
            ),
          if (rejected && reason != null)
            Padding(
              padding: DS.insets(t: 6),
              child: Text(ExpenseStrings.reasonLine(ownerName, reason),
                  style: Ink3D.text(12, FontWeight.w600, BuddyLook.dangerText, height: 1.35, letterSpacing: 0)),
            ),
          if (isOwner)
            Padding(
              padding: DS.insets(t: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SmallPill(key: rejectKey(r.id), label: ExpenseStrings.reject, kind: SmallPillKind.dangerOutline, onTap: working ? null : () => onReject?.call(r)),
                  Gap.h(10),
                  SmallPill(key: acceptKey(r.id), label: ExpenseStrings.accept, kind: SmallPillKind.indigo, busy: working, onTap: () => onAccept?.call(r)),
                ],
              ),
            )
          else if (!rejected)
            Padding(
              padding: DS.insets(t: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  SmallPill(key: withdrawKey(r.id), label: ExpenseStrings.withdraw, kind: SmallPillKind.dangerOutline, busy: working, onTap: () => onWithdraw?.call(r)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class ExpenseRequestsButton extends StatelessWidget {
  const ExpenseRequestsButton({super.key, required this.count, this.onTap});

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => RoundIconButton3D(
        asset: ListingArt.clipboard,
        size: HeaderButton3D.size,
        scaled: false,
        semanticsLabel: ExpenseStrings.requestsTitle,
        badge: count > 0 ? RoundIconButton3D.count('$count', scaled: false) : null,
        onTap: onTap,
      );
}
