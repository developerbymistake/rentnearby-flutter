import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../expense_look.dart';
import '../expense_strings.dart';
import '../models/expense_models.dart';

class ExpenseSuggestionCard extends StatelessWidget {
  const ExpenseSuggestionCard({super.key, required this.suggestion, required this.onSkip, required this.onAdd, this.busy = false});

  static const Key skipKey = ValueKey('expense_suggestion_skip');
  static const Key addKey = ValueKey('expense_suggestion_add');

  final ExpenseSuggestion suggestion;
  final VoidCallback onSkip;
  final VoidCallback onAdd;
  final bool busy;

  @override
  Widget build(BuildContext context) => PlainCard(
        margin: DS.insets(l: 18, t: 12, r: 18),
        padding: DS.sym(h: 14, v: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ExpenseStrings.suggestionTitle(suggestion.name, suggestion.amount),
                style: Ink3D.text(15, FontWeight.w700, Ink3D.title, height: 1.35, letterSpacing: 0)),
            Text(ExpenseStrings.suggestionLine, style: Ink3D.text(12.5, FontWeight.w400, ExpenseLook.copy, letterSpacing: 0)),
            Gap.v(12),
            PillButtonRow(
              gap: 9,
              stackUnder: 200,
              children: [
                WhitePillButton(key: skipKey, tone: ListingTone.indigo, label: ExpenseStrings.skip, onTap: busy ? null : onSkip),
                GradientPillButton(key: addKey, tone: ListingTone.indigo, label: ExpenseStrings.add, onTap: onAdd),
              ],
            ),
          ],
        ),
      );
}
