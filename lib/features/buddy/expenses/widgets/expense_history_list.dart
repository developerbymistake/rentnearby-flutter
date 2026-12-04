import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../shared/buddy_look.dart';
import '../expense_rules.dart';
import '../expense_strings.dart';
import '../models/expense_models.dart';
import '../../../../widgets/empty_section_line.dart';

class ExpenseHistoryList extends StatelessWidget {
  const ExpenseHistoryList({super.key, required this.history, required this.nameOf, this.tail});

  /// Drawn under the lines (the loader of the older ones).
  final Widget? tail;

  final List<ExpenseHistoryLine> history;
  final String Function(String? userId) nameOf;

  @override
  Widget build(BuildContext context) {
    final lines = [for (final h in history) ...ExpenseHistoryCopy.lines(h, nameOf)];
    return PlainCard(
      margin: DS.insets(l: 18, t: 12, r: 18),
      padding: DS.sym(h: 14, v: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(ExpenseStrings.history, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
          Text(ExpenseStrings.historyLine, style: Ink3D.text(12.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
          if (lines.isEmpty) ...[Gap.v(8), const EmptySectionLine(ExpenseStrings.noHistory, padding: EdgeInsets.zero)],
          for (final line in lines) _Line(text: line),
          ?tail,
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.text});

  final ExpenseHistoryText text;

  @override
  Widget build(BuildContext context) {
    final detail = text.detail;
    final em = text.emphasis;
    return Container(
      margin: EdgeInsets.only(top: DS.s(9)),
      padding: EdgeInsets.only(top: DS.s(9)),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: BuddyLook.hairline, width: DS.s(1)))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text.time, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          Text(text.sentence, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          if (detail != null)
            Text.rich(
              TextSpan(children: [
                TextSpan(text: detail),
                if (em != null) TextSpan(text: em, style: Ink3D.text(13, FontWeight.w700, BuddyLook.indigoText, letterSpacing: 0)),
              ]),
              style: Ink3D.text(13, FontWeight.w400, BuddyLook.subText, letterSpacing: 0),
            ),
        ],
      ),
    );
  }
}
