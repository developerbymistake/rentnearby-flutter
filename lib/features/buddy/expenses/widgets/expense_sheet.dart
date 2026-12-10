import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../design/extra/ext_chat.dart';
import '../../../../utils/input_formatters.dart';
import '../../buddy_limits.dart';
import '../../shared/buddy_look.dart';
import '../../shared/widgets/buddy_avatar.dart';
import '../../shared/widgets/buddy_bottom_bar.dart';
import '../../shared/widgets/buddy_confirm_box.dart';
import '../../shared/widgets/buddy_page.dart';
import '../../shared/widgets/buddy_sheet.dart';
import '../../shared/widgets/check_line.dart';
import '../../shared/widgets/money_name.dart';
import '../../shared/widgets/small_pill.dart';
import '../controllers/expense_sheet_controller.dart';
import '../data/expense_requests_api.dart';
import '../data/expense_write_gateway.dart';
import '../data/expenses_api.dart';
import '../expense_deps.dart';
import '../expense_look.dart';
import '../expense_rules.dart';
import '../expense_strings.dart';
import '../models/expense_models.dart';
import '../models/expense_request_models.dart';
import 'amount_pad.dart';
import 'expense_form_parts.dart';
import 'expense_row.dart';
import 'payments_made_dialog.dart';
import 'split_editor.dart';

class ExpenseSheet extends StatefulWidget {
  const ExpenseSheet({super.key, required this.setup, this.api, this.gateway, this.requests});

  static const Key closeKey = ValueKey('expense_sheet_close');
  static const Key amountKey = ValueKey('expense_sheet_amount');
  static const Key titleKey = ValueKey('expense_sheet_title');
  static const Key noteKey = ValueKey('expense_sheet_note');
  static const Key payerKey = ValueKey('expense_sheet_payer');
  static const Key saveKey = ValueKey('expense_sheet_save');
  static const Key refreshKey = ValueKey('expense_sheet_refresh');
  static Key categoryKey(String c) => ValueKey('expense_cat_$c');
  static Key dayKey(int d) => ValueKey('expense_day_$d');
  static Key linkKey(String id) => ValueKey('expense_link_$id');
  static const Key dayRowKey = ValueKey('expense_day_row');
  static Key stepKey(int n, {required bool done}) => ValueKey('expense_step_${n}_${done ? 'done' : 'todo'}');

  final ExpenseSheetSetup setup;
  final ExpensesApi? api;
  final ExpenseWriteGateway? gateway;
  final ExpenseRequestsApi? requests;

  @visibleForTesting
  static ExpenseSheetController? debugLast;

  static Future<SheetSaveEnd?> show(BuildContext context, ExpenseSheetSetup setup, {ExpensesApi? api, ExpenseWriteGateway? gateway}) =>
      Navigator.of(context, rootNavigator: true).push<SheetSaveEnd>(
        MaterialPageRoute(
          // Keeps Get.currentRoute and Get.arguments of the page underneath, which the trip-gone hook reads.
          settings: RouteSettings(name: Get.currentRoute, arguments: Get.arguments),
          builder: (_) => ExpenseSheet(setup: setup, api: api, gateway: gateway),
        ),
      );

  @override
  State<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends State<ExpenseSheet> {
  late final String _tag = 'expense_sheet_${identityHashCode(this)}';
  late final ExpenseSheetController c;
  final GlobalKey _selectedChip = GlobalKey();
  final GlobalKey _focusedRow = GlobalKey();

  @override
  void initState() {
    super.initState();
    c = Get.put(ExpenseSheetController(widget.setup, api: widget.api, gateway: widget.gateway, requests: widget.requests), tag: _tag);
    ExpenseSheet.debugLast = c;
    _scroll();
    _workers = [
      ever(c.link, (_) => _scroll()),
      ever(c.day, (_) => _scroll()),
      ever(c.typed, (_) => _scroll()),
      ever(c.focus, (_) => _scrollRow()),
      ever<bool>(c.padOpen, (open) {
        if (open) FocusManager.instance.primaryFocus?.unfocus();
        _scroll();
        _scrollRow();
      }),
    ];
  }

  late final List<Worker> _workers;

  void _scroll() => WidgetsBinding.instance.addPostFrameCallback((_) => _showSelected());

  @override
  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    Get.delete<ExpenseSheetController>(tag: _tag);
    super.dispose();
  }

  void _showSelected() {
    final ctx = _selectedChip.currentContext;
    if (ctx == null || !mounted) return;
    final ro = ctx.findRenderObject();
    final position = Scrollable.maybeOf(ctx)?.position;
    if (ro == null || position == null) return;
    position.ensureVisible(ro, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
    position.ensureVisible(ro, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
  }

  void _scrollRow() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _focusedRow.currentContext;
        if (ctx == null || !mounted || !c.padOpen.value) return;
        Scrollable.ensureVisible(ctx, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      });

  // Back (arrow or system) closes the number pad first.
  Future<void> _close() async {
    if (c.saving.value) return;
    if (c.padOpen.value) {
      c.blurPad();
      return;
    }
    if (c.isEdit ? c.isDirty : c.hasTyped) {
      final discard = await BuddyConfirmBox.ask(
        context,
        art: ExpenseLook.warning,
        artInside: true,
        title: ExpenseStrings.discardTitle,
        cancelLabel: ExpenseStrings.discardKeep,
        confirmLabel: ExpenseStrings.discard,
        confirmKind: ConfirmKind.danger,
      );
      if (!discard || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  Future<bool> _askDuplicate(ExpenseMatch m) {
    final paid = m.paidByUserId;
    final p = paid == null ? null : c.person(paid);
    final payer = p == null ? '' : (p.isMe ? ExpenseStrings.paidByYou : ExpenseStrings.paidBy(ExpenseStrings.firstName(p.name)));
    return BuddyConfirmBox.ask(
      context,
      art: ExpenseLook.warning,
      artInside: true,
      title: ExpenseStrings.alreadyTitle,
      body: ExpenseStrings.alreadyBody,
      content: PlainCard(
        padding: EdgeInsets.zero,
        child: ExpenseRow(
          item: ExpenseItem(
            id: 'match',
            title: m.title,
            category: c.category.value ?? ExpenseCategory.other,
            amount: m.amount,
            dayNumber: m.dayNumber,
            paidByUserId: paid ?? '',
            sharedBy: 0,
            myShare: 0,
            version: 1,
            edited: false,
          ),
          first: true,
          payerLabel: '',
          line: payer.isEmpty ? ExpenseStrings.dayChip(m.dayNumber) : ExpenseStrings.matchLine(m.dayNumber, payer),
          shareText: '',
        ),
      ),
      confirmLabel: ExpenseStrings.addAnyway,
    );
  }

  Future<void> _save({bool ack = false, bool allowDuplicate = false}) async {
    final end = await c.save(ack: ack, allowDuplicate: allowDuplicate);
    if (!mounted) return;
    switch (end) {
      case SheetSaveEnd.none:
        return;
      case SheetSaveEnd.needsAck:
        final ok = await PaymentsMadeDialog.ask(context, c.ackNames);
        if (ok && mounted) await _save(ack: true);
      case SheetSaveEnd.duplicate:
        final again = await _askDuplicate(c.match!);
        if (again && mounted) await _save(allowDuplicate: true);
      case SheetSaveEnd.closeRefused:
        ExpenseDeps.toast(c.closeLine ?? '');
        Navigator.of(context).pop(end);
      default:
        Navigator.of(context).pop(end);
    }
  }

  Future<void> _pickPayer() async {
    c.blurPad();
    final people = [for (final p in c.people) if ((!p.isFormer && !p.isDeleted) || p.userId == c.payer.value) p];
    final picked = await BuddySheet.show<String>(
      context,
      title: ExpenseStrings.choosePayer,
      tone: BuddyLook.indigo,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in people)
            CheckLine(
              key: ValueKey('payer_${p.userId}'),
              leading: BuddyAvatar(initial: p.initial, seed: p.userId, size: BuddyAvatarSize.sm, photoUrl: p.photoUrl),
              title: p.name,
              titleWidget: MoneyName(person: p, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              checked: p.userId == c.payer.value,
              round: true,
              tone: BuddyLook.indigo,
              onTap: () => Navigator.of(ctx).pop(p.userId),
            ),
        ],
      ),
    );
    if (picked != null) c.pickPayer(picked);
  }

  void _saveOff() {
    if (c.focus.value == ExpenseSheetController.amountFocus) c.blurPad();
    c.attemptOnOff();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Obx(() {
          final padUp = c.padOpen.value;
          final amountPad = padUp && c.focus.value == ExpenseSheetController.amountFocus;
          return BuddyPage(
            title: _title,
            header: _header(),
            scroll: false,
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: padUp ? c.blurPad : null,
              child: SingleChildScrollView(
                padding: DS.insets(l: 16, t: 12, r: 16, b: 16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _body(amountOnly: amountPad)),
              ),
            ),
            bottomBar: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_bar(withInset: !padUp), if (padUp) AmountPad(onKey: c.key)],
            ),
          );
        }),
      ),
    );
  }

  String get _title => c.setup.isRequest ? ExpenseStrings.paidTitle : (c.isEdit ? ExpenseStrings.editTitle : ExpenseStrings.addTitle);

  Widget _fitLine(String text, TextStyle style) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, softWrap: false, style: style),
      );

  Widget _header() {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(18), 0),
        child: Row(
          children: [
            ChatRoundButton3D(
              tapKey: ExpenseSheet.closeKey,
              icon: Icons.chevron_left_rounded,
              onTap: _close,
              tooltip: ExpenseStrings.back,
              tone: ListingTone.indigo,
              size: HeaderButton3D.size,
              scaled: false,
            ),
            Gap.h(12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: _fitLine(_title, Ink3D.text(narrow ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2))),
                  Obx(() => _fitLine(c.subtitle, Ink3D.text(12.5, FontWeight.w400, ExpenseLook.copy, height: 1.5, letterSpacing: 0))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body({required bool amountOnly}) {
    final amountErr = c.errorOf(ExpenseField.amount);
    final titleErr = c.errorOf(ExpenseField.title);
    final catErr = c.errorOf(ExpenseField.category);
    final top = c.topError.value;
    final typed = c.typed.value;
    return [
      if (c.conflict.value)
        ExpenseStrip(
          action: SmallPill(key: ExpenseSheet.refreshKey, label: ExpenseStrings.refresh, onTap: c.refreshAfterConflict, kind: SmallPillKind.indigo, busy: c.refreshing.value),
          child: Text(ExpenseStrings.conflict, style: Ink3D.text(13, FontWeight.w700, BuddyLook.dangerText, height: 1.35, letterSpacing: 0)),
        ),
      if (typed != null)
        ExpenseStrip(
          amber: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(ExpenseStrings.youTyped, style: Ink3D.text(12, FontWeight.w700, ExpenseLook.amberText, letterSpacing: 0.3)),
              Text(typed, style: Ink3D.text(13, FontWeight.w600, ExpenseLook.amberText, height: 1.4, letterSpacing: 0)),
            ],
          ),
        ),
      if (top != null) ExpenseStrip(child: Text(top, style: Ink3D.text(13, FontWeight.w700, BuddyLook.dangerText, height: 1.35, letterSpacing: 0))),
      if (c.conflict.value || typed != null || top != null) Gap.v(10),
      _amountCard(bad: amountErr != null),
      if (amountErr != null) ExpenseLine(amountErr),
      if (amountOnly)
        Padding(
          padding: DS.insets(t: 18),
          child: Text(ExpenseStrings.nextWhatFor, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, ExpenseLook.copy, letterSpacing: 0)),
        )
      else ...[
        _card(
          1,
          done: c.title.value.trim().isNotEmpty && c.category.value != null,
          title: ExpenseStrings.whatFor,
          children: [
            ExpenseFieldBox(
              tone: titleErr != null ? FieldTone.bad : FieldTone.normal,
              child: TextField(
                key: ExpenseSheet.titleKey,
                controller: c.titleCtl,
                onChanged: c.onTitle,
                onTap: c.titleFocused,
                maxLength: BuddyLimits.titleMax,
                inputFormatters: noEmojiInputFormatters,
                textCapitalization: TextCapitalization.sentences,
                style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0),
                decoration: _input(ExpenseStrings.titleHint),
              ),
            ),
            if (titleErr != null) ExpenseLine(titleErr),
            Gap.v(10),
            _categories(),
            if (catErr != null) ExpenseLine(catErr),
          ],
        ),
        _card(2, done: true, title: ExpenseStrings.whichDay, children: [_links()]),
        _card(3, done: c.person(c.payer.value) != null, title: ExpenseStrings.paidByLabel, children: [_payer()]),
        _card(4, done: _splitDone, title: c.setup.isRequest ? ExpenseStrings.whoFor : ExpenseStrings.splitAmong, children: [SplitEditor(c: c, focusedKey: _focusedRow)]),
        _note(),
      ],
    ];
  }

  bool get _splitDone {
    final n = c.sharers.length;
    if (ExpenseRules.amountError(c.amount) != null || n < 1 || n > BuddyLimits.maxSharers) return false;
    return c.mode.value != SplitMode.custom || c.custom.isValid;
  }

  Widget _amountCard({required bool bad}) {
    final zero = (c.amount ?? 0) == 0;
    return Tap3D(
      tapKey: ExpenseSheet.amountKey,
      onTap: c.tapAmount,
      label: ExpenseStrings.amount,
      exclude: true,
      child: Container(
        padding: DS.sym(h: 20, v: 16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [DesignColors.brandRoyal, DesignColors.brandNavy], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: DS.br(CardRadius.hero),
          border: bad ? Border.all(color: ExpenseLook.fieldBad, width: DS.s(2)) : null,
          boxShadow: [BoxShadow(color: DesignColors.brandRoyal45, offset: DS.shadowOffset(const Offset(1.1, 4)), blurRadius: DS.shadowBlur(10))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ExpenseStrings.amountWhole, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w600, DesignColors.onPrimary, letterSpacing: 0)),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(ExpenseStrings.amountBox(c.amount),
                  maxLines: 1, style: Ink3D.text(34, FontWeight.w700, DesignColors.tint(DesignColors.onPrimary, zero ? Alpha.v55 : Alpha.full), height: 1.2, letterSpacing: 0)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(int number, {required bool done, required String title, required List<Widget> children}) => Container(
        margin: DS.insets(t: 12),
        padding: DS.all(14),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: ExpenseShape.corner(24), boxShadow: ExpenseShape.card()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  key: ExpenseSheet.stepKey(number, done: done),
                  width: DS.s(26),
                  height: DS.s(26),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: done ? ExpenseLook.okBorder : DesignColors.brandTint, shape: BoxShape.circle),
                  child: done
                      ? Icon(Icons.check_rounded, size: DS.s(17), color: DesignColors.onPrimary)
                      : Text('$number', textScaler: TextScaler.noScaling, style: Ink3D.text(12, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0)),
                ),
                Gap.h(9),
                Expanded(child: Semantics(header: true, child: Text(title, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)))),
              ],
            ),
            Gap.v(10),
            ...children,
          ],
        ),
      );

  Widget _note() => Container(
        margin: DS.insets(t: 12),
        padding: DS.sym(h: 16, v: 4),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: ExpenseShape.corner(24), boxShadow: ExpenseShape.card()),
        child: TextField(
          key: ExpenseSheet.noteKey,
          controller: c.noteCtl,
          onTap: c.titleFocused,
          maxLength: BuddyLimits.noteMax,
          inputFormatters: noEmojiInputFormatters,
          textCapitalization: TextCapitalization.sentences,
          style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0),
          decoration: _input(ExpenseStrings.note),
        ),
      );

  InputDecoration _input(String hint) => InputDecoration(
        isDense: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        counterText: '',
        contentPadding: DS.sym(v: 10),
        hintText: hint,
        hintStyle: Ink3D.text(15, FontWeight.w400, ExpenseLook.placeholder, letterSpacing: 0),
      );

  Widget _categories() {
    final cats = ExpenseCategory.all;
    Widget chip(String cat) {
      final on = c.category.value == cat;
      return Tap3D(
        tapKey: ExpenseSheet.categoryKey(cat),
        onTap: () => c.pickCategory(cat),
        selected: on,
        label: cat,
        exclude: true,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(46)),
          alignment: Alignment.center,
          padding: DS.sym(h: 6),
          decoration: BoxDecoration(
            color: on ? null : DesignColors.scaffold,
            gradient: on ? ListingTone.indigo.gradient : null,
            borderRadius: ExpenseShape.corner(20),
            boxShadow: on ? [BoxShadow(color: DesignColors.brandRoyal40, offset: DS.shadowOffset(const Offset(1.1, 4)), blurRadius: DS.shadowBlur(8))] : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(cat, maxLines: 1, softWrap: false, style: Ink3D.text(13, FontWeight.w700, on ? DesignColors.onPrimary : BuddyLook.subText, letterSpacing: 0)),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) Gap.v(8),
          Row(children: [
            for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.h(8), Expanded(child: chip(cats[r * 3 + i]))],
          ]),
        ],
      ],
    );
  }

  Widget _chip({required String label, String? art, required bool on, required VoidCallback onTap, required Key tapKey}) {
    final chip = Container(
      constraints: BoxConstraints(minHeight: DS.s(40)),
      padding: DS.sym(h: 14),
      decoration: BoxDecoration(
        color: on ? DesignColors.brandTint : DesignColors.surface,
        borderRadius: DS.circular(20),
        border: Border.all(color: on ? DesignColors.brandRoyal : ExpenseLook.fieldBorder, width: DS.s(1.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (art != null) ...[Image.asset(art, width: DS.s(22), height: DS.s(22)), Gap.h(6)],
          Text(label, maxLines: 1, softWrap: false, style: Ink3D.text(12.5, FontWeight.w700, on ? DesignColors.brandNavy : BuddyLook.subText, letterSpacing: 0)),
        ],
      ),
    );
    return Padding(
      key: on ? _selectedChip : null,
      padding: DS.insets(r: 8),
      child: Tap3D(tapKey: tapKey, onTap: onTap, selected: on, label: label, exclude: true, child: chip),
    );
  }

  Widget _links() {
    final setup = c.setup;
    final selected = c.link.value;
    final links = [for (final l in setup.links) if (!l.cancelled || l.id == selected?.id) l]
      ..sort((a, b) => a.kind == b.kind ? 0 : (a.kind == ExpenseLinkKind.taxi ? -1 : 1));
    final stays = links.where((l) => l.kind == ExpenseLinkKind.stay).length;
    return SingleChildScrollView(
      key: ExpenseSheet.dayRowKey,
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var d = 1; d <= setup.dayCount; d++)
            _chip(
              tapKey: ExpenseSheet.dayKey(d),
              label: _dayLabel(d, on: selected == null && c.day.value == d),
              on: selected == null && c.day.value == d,
              onTap: () => c.pickDay(d),
            ),
          for (final l in links)
            _chip(
              tapKey: ExpenseSheet.linkKey(l.id),
              label: l.kind == ExpenseLinkKind.taxi
                  ? ExpenseStrings.bookedTaxi
                  : (stays > 1 ? ExpenseStrings.bookedStayNamed(l.label) : ExpenseStrings.bookedStay),
              art: ExpenseLook.linkArt(l.kind),
              on: selected?.id == l.id,
              onTap: () => c.pickLink(l),
            ),
        ],
      ),
    );
  }

  String _dayLabel(int d, {required bool on}) {
    if (!on) return ExpenseStrings.dayChip(d);
    if (d == c.setup.dayToday) return ExpenseStrings.dayChipToday(d);
    final date = c.dateOf(d);
    return date == null ? ExpenseStrings.dayChip(d) : ExpenseStrings.dayDate(d, date);
  }

  Widget _payer() {
    final p = c.person(c.payer.value);
    final fixed = c.setup.isRequest;
    return Tap3D(
      tapKey: ExpenseSheet.payerKey,
      label: ExpenseStrings.paidByLabel,
      exclude: true,
      onTap: fixed ? null : _pickPayer,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: DS.s(44)),
        child: Row(
          children: [
            if (p != null) ...[BuddyAvatar(initial: p.initial, seed: p.userId, size: BuddyAvatarSize.sm, photoUrl: p.photoUrl), Gap.h(10)],
            Expanded(
              child: Text(p == null ? '' : (p.isMe ? ExpenseStrings.you(p.name) : p.name),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
            ),
            if (!fixed) ...[
              Gap.h(8),
              Text(ExpenseStrings.change, style: Ink3D.text(13, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0)),
              Icon(Icons.chevron_right_rounded, size: DS.s(20), color: DesignColors.brandNavy),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bar({required bool withInset}) {
    final valid = c.valid;
    final to = c.setup.requestTo;
    final pill = GradientPillButton(
      key: ExpenseSheet.saveKey,
      tone: BuddyLook.indigo,
      label: to != null ? ExpenseStrings.sendTo(to) : (c.isEdit ? ExpenseStrings.saveChanges : ExpenseStrings.saveExpense),
      enabled: valid,
      loading: c.saving.value,
      offColor: ExpenseLook.pillDisabled,
      onTap: _save,
    );
    final child = valid ? pill : GestureDetector(behavior: HitTestBehavior.opaque, onTap: _saveOff, child: pill);
    final bar = BuddyBottomBar(line: to == null ? null : ExpenseStrings.checksFirst(to), children: [child]);
    if (withInset) return bar;
    return MediaQuery.removePadding(context: context, removeBottom: true, child: bar);
  }
}

