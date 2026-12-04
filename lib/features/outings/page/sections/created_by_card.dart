import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../buddy/expenses/expense_strings.dart';
import '../../../buddy/shared/widgets/buddy_avatar.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../outing_page_strings.dart';
import 'outing_section_card.dart';

/// "Created by" (mock `.crt`): owner photo 54 and name; opens the profile.
class CreatedByCard extends StatelessWidget {
  const CreatedByCard({super.key, required this.owner, this.onOpen});

  final PersonLite owner;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        BuddyAvatar(initial: owner.initial, seed: owner.userId.isEmpty ? owner.name : owner.userId, photoUrl: owner.photoUrl),
        Gap.h(14),
        Expanded(child: Text(owner.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
        if (onOpen != null) Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
      ],
    );
    return OutingSectionCard(
      title: OutingStrings.createdBy,
      child: Semantics(
        button: onOpen != null,
        label: owner.name,
        excludeSemantics: true,
        child: onOpen == null ? row : Tap3D(onTap: onOpen, child: row),
      ),
    );
  }
}

/// LIVE card of a started plan (frame 16): title with the red LIVE tag and "On the road now · dates".
class LiveCard extends StatelessWidget {
  const LiveCard({super.key, required this.title, required this.dates});

  final String title;
  final String dates;

  static const Key cardKey = ValueKey('outing_live_card');

  @override
  Widget build(BuildContext context) => OutingSectionCard(
        key: cardKey,
        title: title,
        titleTrailing: Padding(
          padding: DS.gapInsets(l: 8),
          child: Container(
            padding: DS.sym(h: 9, v: 2),
            decoration: BoxDecoration(color: OutingLook.badgeFill, borderRadius: DS.circular(10)),
            child: Text(OutingStrings.live, style: Ink3D.text(11, FontWeight.w700, Colors.white, letterSpacing: 0)),
          ),
        ),
        child: Text(OutingStrings.onTheRoad(dates), style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.55, letterSpacing: 0)),
      );
}

/// Trip expenses entry of a started plan (frame 16) and of an ended one (#triprem E). While running, "No expenses yet."
/// only when [hasExpenses] is known false; unknown (null) shows no line. [line] and [pill] replace the defaults.
class ExpensesEntryCard extends StatelessWidget {
  const ExpensesEntryCard({super.key, required this.onOpen, required this.tone, this.hasExpenses, this.line, this.pill});

  final VoidCallback onOpen;
  final ListingTone tone;
  final bool? hasExpenses;
  final String? line;

  final String? pill;

  static const Key cardKey = ValueKey('outing_expenses_card');
  static const Key pillKey = ValueKey('outing_expenses_pill');

  @override
  Widget build(BuildContext context) {
    final label = pill ?? OutingStrings.add;
    final text = line ?? (hasExpenses == false ? OutingPageStrings.noExpenses : null);
    final semantics = label == OutingStrings.add
        ? ExpenseStrings.addTitle
        : (label == OutingPageStrings.view ? OutingPageStrings.viewExpenses : label);
    return OutingSectionCard(
      key: cardKey,
      title: OutingStrings.tripExpenses,
      action: OutingPill(key: pillKey, label: label, tone: tone, onTap: onOpen, semanticsLabel: semantics),
      child: text == null ? const SizedBox.shrink() : Text(text, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.55, letterSpacing: 0)),
    );
  }
}
