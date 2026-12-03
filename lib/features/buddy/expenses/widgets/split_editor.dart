import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../shared/buddy_format.dart';
import '../../shared/buddy_look.dart';
import '../../shared/models/person_models.dart';
import '../../shared/widgets/buddy_avatar.dart';
import '../../shared/widgets/money_name.dart';
import '../controllers/expense_sheet_controller.dart';
import '../expense_look.dart';
import '../expense_rules.dart';
import '../expense_strings.dart';
import '../models/expense_models.dart';
import 'expense_form_parts.dart';

class SplitEditor extends StatelessWidget {
  const SplitEditor({super.key, required this.c, this.focusedKey});

  static Key rowKey(String userId) => ValueKey('split_row_$userId');
  static Key boxKey(String userId) => ValueKey('split_box_$userId');
  static Key modeKey(String mode) => ValueKey('split_mode_$mode');
  static const Key trackKey = ValueKey('split_track');
  static const List<String> modes = [SplitMode.all, SplitMode.chosen, SplitMode.custom];
  static const List<String> modeLabels = [ExpenseStrings.splitAll, ExpenseStrings.splitChosen, ExpenseStrings.splitCustom];

  final ExpenseSheetController c;
  final Key? focusedKey;

  bool get _noAmount => (c.amount ?? 0) < 1;

  @override
  Widget build(BuildContext context) => Obx(() {
        final mode = c.mode.value;
        c.amountDigits.value;
        c.chosen.length;
        c.customDigits.length;
        c.payer.value;
        c.lastCustom.value;
        c.people.length;
        final err = c.errorOf(ExpenseField.sharers);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _track(mode),
            Gap.v(6),
            if (mode == SplitMode.all) ...[
              if (!_noAmount) ..._allRows(),
              if (_noAmount) _hint() else ?_summary(),
            ],
            if (mode == SplitMode.chosen) ...[
              ..._chosenRows(),
              if (err != null) _strip(err, FieldLineTone.bad) else if (_noAmount) _hint() else ?_summary(),
            ],
            if (mode == SplitMode.custom) ...[
              ..._customRows(),
              _customLine(),
            ],
          ],
        );
      });

  Widget _track(String mode) => Container(
        key: trackKey,
        padding: DS.all(5),
        decoration: BoxDecoration(
          color: DesignColors.brandTint,
          borderRadius: DS.circular(26),
          border: Border.all(color: DesignColors.brandLine, width: DS.s(1)),
        ),
        child: Row(
          children: [
            for (var i = 0; i < modes.length; i++) Expanded(child: _segment(modes[i], modeLabels[i], on: modes[i] == mode)),
          ],
        ),
      );

  Widget _segment(String mode, String label, {required bool on}) => Tap3D(
        tapKey: modeKey(mode),
        onTap: () => c.pickMode(mode),
        selected: on,
        label: label,
        exclude: true,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(40)),
          alignment: Alignment.center,
          padding: DS.sym(h: 4),
          decoration: on
              ? BoxDecoration(
                  gradient: ListingTone.indigo.gradient,
                  borderRadius: DS.circular(20),
                  boxShadow: [BoxShadow(color: DesignColors.brandRoyal40, offset: DS.shadowOffset(const Offset(1.1, 3)), blurRadius: DS.shadowBlur(8))],
                )
              : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, softWrap: false, style: Ink3D.text(13, FontWeight.w700, on ? DesignColors.onPrimary : BuddyLook.subText, letterSpacing: 0)),
          ),
        ),
      );

  Widget _strip(String text, FieldLineTone tone) => Container(
        margin: DS.insets(t: 8),
        padding: DS.insets(l: 8, r: 8, b: 8),
        decoration: BoxDecoration(
          color: tone == FieldLineTone.bad ? ExpenseLook.dangerBg : ListingPalette.forest.tint,
          borderRadius: ExpenseShape.corner(16),
        ),
        child: ExpenseLine(text, tone: tone, center: true),
      );

  Widget _hint() => _strip(ExpenseStrings.enterAmountForShares, FieldLineTone.ok);

  String _name(MoneyPerson p) => c.isEdit ? BuddyFormat.moneyName(p) : p.name;

  Widget _nameText(MoneyPerson p, {bool you = true}) {
    final base = Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0);
    if (c.isEdit) return Text.rich(TextSpan(children: MoneyName.spans(p, base, showYou: you)), maxLines: 1, overflow: TextOverflow.ellipsis);
    return Text(p.isMe && you ? ExpenseStrings.you(p.name) : p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: base);
  }

  Widget? _summary() {
    final e = c.equal;
    if (e == null) return null;
    final n = e.shares.length;
    final text = e.leftover == 0
        ? ExpenseStrings.each(e.each, n)
        : c.mode.value == SplitMode.chosen
            ? ExpenseStrings.sharedBy(n)
            : ExpenseStrings.leftover(e.leftover, c.person(e.leftoverUserId ?? '')?.name ?? '');
    return _strip(text, FieldLineTone.ok);
  }

  BoxDecoration _line(bool first) => BoxDecoration(border: first ? null : Border(top: BorderSide(color: BuddyLook.hairline, width: DS.s(1))));

  Widget _amountText(int share) => Text(BuddyFormat.rupees(share), maxLines: 1, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0));

  List<Widget> _allRows() {
    final people = c.currentPeople;
    return [
      for (var i = 0; i < people.length; i++)
        Container(
          constraints: BoxConstraints(minHeight: DS.s(46)),
          padding: DS.sym(v: 5),
          decoration: _line(i == 0),
          child: Row(
            children: [
              BuddyAvatar(initial: people[i].initial, seed: people[i].userId, size: BuddyAvatarSize.sm, photoUrl: people[i].photoUrl),
              Gap.h(10),
              Expanded(child: _nameText(people[i])),
              Gap.h(10),
              _amountText(c.shareOf(people[i].userId)),
            ],
          ),
        ),
    ];
  }

  List<Widget> _chosenRows() {
    final rows = c.rows;
    final anyTicked = rows.any((r) => r.ticked);
    return [
      for (var i = 0; i < rows.length; i++) _chosenRow(rows[i], first: i == 0, anyTicked: anyTicked),
    ];
  }

  Widget _chosenRow(SplitRow r, {required bool first, required bool anyTicked}) {
    final p = r.person;
    Widget? sub;
    Widget? trailing;
    if (r.locked) {
      sub = Text(ExpenseStrings.leftCannotAdd, style: Ink3D.text(12, FontWeight.w600, ExpenseLook.leftText, letterSpacing: 0));
    } else if (r.ticked && r.former) {
      sub = Text(ExpenseStrings.leftTrip(r.share), style: Ink3D.text(12, FontWeight.w600, ExpenseLook.leftText, letterSpacing: 0));
    } else if (r.ticked) {
      if (!_noAmount) trailing = _amountText(r.share);
    } else if (anyTicked) {
      trailing = Text(ExpenseStrings.notInThis, textAlign: TextAlign.end, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0));
    }
    final box = Container(
      width: DS.s(26),
      height: DS.s(26),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: DS.circular(8),
        gradient: r.ticked ? ListingTone.indigo.gradient : null,
        color: r.locked ? ExpenseLook.offFill : null,
        border: r.ticked ? null : Border.all(color: r.locked ? ExpenseLook.offEdge : BuddyLook.checkOff, width: DS.s(2)),
      ),
      child: r.ticked ? Icon(Icons.check_rounded, size: DS.s(18), color: DesignColors.onPrimary) : null,
    );
    final dim = r.locked || (!r.ticked && anyTicked);
    final row = Container(
      constraints: BoxConstraints(minHeight: DS.s(50)),
      padding: DS.sym(v: 6),
      decoration: _line(first),
      child: Row(
        children: [
          box,
          Gap.h(10),
          BuddyAvatar(initial: p.initial, seed: p.userId, size: BuddyAvatarSize.sm, photoUrl: p.photoUrl),
          Gap.h(10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_nameText(p), ?sub])),
          if (trailing != null) ...[Gap.h(8), ConstrainedBox(constraints: BoxConstraints(maxWidth: DS.s(120)), child: trailing)],
        ],
      ),
    );
    return Opacity(
      opacity: dim ? Alpha.v55 : Alpha.full,
      child: Tap3D(tapKey: rowKey(p.userId), onTap: r.locked ? null : () => c.toggle(p), toggled: r.ticked, label: _name(p), child: row),
    );
  }

  List<Widget> _customRows() {
    final people = [for (final p in c.listPeople) if (!c.lockedOut(p)) p];
    final check = c.custom;
    return [
      for (var i = 0; i < people.length; i++) _customRow(people[i], first: i == 0, difference: check.difference, amountOk: !_noAmount),
    ];
  }

  Widget _customRow(MoneyPerson p, {required bool first, required int difference, required bool amountOk}) {
    final digits = c.customDigits[p.userId] ?? '';
    final value = ExpenseRules.parse(digits);
    final focused = c.focus.value == ExpenseSheetController.customFocus(p.userId);
    final tone = difference == 0 && amountOk
        ? FieldTone.ok
        : c.lastCustom.value == p.userId
            ? FieldTone.bad
            : focused
                ? FieldTone.on
                : FieldTone.normal;
    final box = Tap3D(
      tapKey: boxKey(p.userId),
      onTap: () => c.tapCustom(p.userId),
      label: _name(p),
      exclude: true,
      child: Container(
        width: DS.s(118),
        constraints: BoxConstraints(minHeight: DS.s(44)),
        padding: DS.sym(h: 12),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(borderRadius: ExpenseShape.corner(18), border: Border.all(color: ExpenseShape.border(tone), width: DS.s(2))),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(ExpenseStrings.amountBox(value),
              maxLines: 1,
              style: Ink3D.text(15, FontWeight.w700, tone == FieldTone.bad ? BuddyLook.dangerText : (tone == FieldTone.ok ? ExpenseLook.okText : Ink3D.title), letterSpacing: 0)),
        ),
      ),
    );
    return Container(
      key: focused ? focusedKey : null,
      constraints: BoxConstraints(minHeight: DS.s(50)),
      padding: DS.sym(v: 6),
      decoration: _line(first),
      child: Row(children: [
        BuddyAvatar(initial: p.initial, seed: p.userId, size: BuddyAvatarSize.sm, photoUrl: p.photoUrl),
        Gap.h(10),
        Expanded(child: _nameText(p)),
        Gap.h(10),
        box,
      ]),
    );
  }

  Widget _customLine() {
    if (_noAmount) return _hint();
    final check = c.custom;
    if (check.difference > 0) return _strip(ExpenseStrings.leftToAssign(check.difference), FieldLineTone.bad);
    if (check.difference < 0) return _strip(ExpenseStrings.moreThanAmount(-check.difference), FieldLineTone.bad);
    return _strip(ExpenseStrings.allAssigned, FieldLineTone.ok);
  }
}
