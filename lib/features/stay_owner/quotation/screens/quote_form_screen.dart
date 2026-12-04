import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../design/design.dart';
import '../../../../design/extra/tone_segment_control.dart';
import '../../../../utils/app_toast.dart';
import '../../../../utils/input_formatters.dart';
import '../../../owner_core/strings/owner_shared_strings.dart';
import '../../../owner_core/ui/owner_ui.dart';
import '../../calendar/widgets/stay_calendar_widgets.dart';
import '../../strings/stay_quote_strings.dart';
import '../../widgets/stay_widgets.dart';
import '../controllers/quote_form_controller.dart';
import '../data/quote_models.dart';
import '../model/quote_draft.dart';
import '../model/quote_money.dart';
import '../model/quote_source.dart';
import '../model/quote_words.dart';
import '../pdf/quote_engine.dart';
import '../pdf/quote_log.dart';
import '../pdf/quote_templates.dart';
import '../widgets/quote_enquiry_pick_sheet.dart';
import '../widgets/quote_line_card.dart';
import '../widgets/quote_line_sheet.dart';

enum _Fold { guest, stay, payments, discount, note, terms, date }

// One page: type, guest, stay, items, totals, then the optional parts as closed rows.
class QuoteFormScreen extends StatefulWidget {
  const QuoteFormScreen({super.key, required this.args, this.source, this.engine});

  final Map<String, dynamic> args;
  final QuoteSource? source;
  final QuoteEngineApi? engine;

  @override
  State<QuoteFormScreen> createState() => _QuoteFormScreenState();
}

class _QuoteFormScreenState extends State<QuoteFormScreen> with WidgetsBindingObserver {
  late final QuoteSource _source = widget.source ?? AppQuoteSource();
  late final QuoteEngineApi _engine = widget.engine ?? QuoteEngine.instance;
  QuoteFormController? _c;
  Timer? _warm;
  bool _opening = false;
  final _open = <_Fold>{};
  final _guestKey = GlobalKey();
  final _stayKey = GlobalKey();
  final _itemsKey = GlobalKey();
  final _totalsKey = GlobalKey();
  final _paymentsKey = GlobalKey();
  final _discountKey = GlobalKey();
  final _dateKey = GlobalKey();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _booked = TextEditingController();
  final _discount = TextEditingController();
  final _gst = TextEditingController();
  final _note = TextEditingController();
  final _terms = TextEditingController();
  final _cancel = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final ok = await _source.ensureReady(context, appTemplateVersion: QuoteTemplates.version);
    if (!mounted) return;
    if (!ok) {
      Get.back<void>();
      return;
    }
    final QuoteFormController? c;
    try {
      c = await QuoteFormController.open(widget.args, _source);
    } catch (e) {
      final f = QuoteEngineException.from(e, 'open');
      QuoteLog.warn('form open failed: ${f.code} $e');
      if (!mounted) return;
      AppToast.info('${OwnerSharedStrings.somethingWrong}\n${StayQuoteStrings.errorCode(f.code)}');
      Get.back<void>();
      return;
    }
    if (!mounted) return;
    if (c == null) {
      AppToast.info(StayQuoteStrings.firstOpenOffline);
      Get.back<void>();
      return;
    }
    final d = c.draft.value;
    _name.text = d.guestName;
    _phone.text = d.guestPhone;
    _booked.text = d.bookedBy;
    _discount.text = d.discount == 0 ? '' : '${d.discount}';
    _gst.text = d.gstBp == 0 ? '' : QuoteMoney.bpText(d.gstBp);
    _note.text = d.note;
    _terms.text = d.termsText;
    _cancel.text = d.cancellationText;
    setState(() => _c = c);
    _warm = Timer(const Duration(milliseconds: 300), () => _engine.warmUp(QuoteTemplates.safe(d.template)).catchError((_) {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _c?.flush().ignore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _warm?.cancel();
    for (final t in [_name, _phone, _booked, _discount, _gst, _note, _terms, _cancel]) {
      t.dispose();
    }
    final c = _c;
    if (c != null) {
      c.flush().ignore();
      if (identical(QuoteFormController.maybe, c)) Get.delete<QuoteFormController>(tag: QuoteFormController.tag, force: true);
    }
    _engine.dispose().ignore();
    super.dispose();
  }

  Future<void> _pickEnquiry(QuoteFormController c) async {
    final p = await QuoteEnquiryPickSheet.pick(context);
    if (p == null || !mounted) return;
    c.applyPrefill(p);
    final d = c.draft.value;
    _name.text = d.guestName;
    _phone.text = d.guestPhone;
  }

  // G14: after Business details the form reads the new GSTIN, logo, terms and bank at once.
  Future<void> _openBusiness(QuoteFormController c) async {
    await Get.toNamed<dynamic>(AppRoutes.stayQuotationBusiness);
    if (!mounted) return;
    await c.refreshBusiness(_source);
  }

  Future<void> _pickStay(QuoteFormController c) async {
    final d = c.draft.value;
    final r = await TemplateCalendarPopup.pickRange(context, initialStart: d.checkIn, initialEnd: d.checkOut);
    if (r != null && mounted) c.setDates(r.start, r.end);
  }

  Future<void> _pickDate(QuoteFormController c, {required bool valid}) async {
    final d = c.draft.value;
    final picked = await TemplateCalendarPopup.pickDate(
      context,
      initial: valid ? d.validTill : d.date,
      first: valid ? d.date : null,
      label: valid ? StayQuoteStrings.validTill : StayQuoteStrings.date,
    );
    if (picked == null || !mounted) return;
    valid ? c.setValidTill(picked) : c.setDate(picked);
  }

  Future<void> _line(QuoteFormController c, {QuoteLine? line, String? preset}) async {
    if (line == null && !c.canAddLine) return;
    final r = await QuoteLineSheet.show(context, line: line, defaultNights: c.defaultNights, preset: preset);
    if (r == null) return;
    if (line == null) {
      c.addLine(description: r.description, rate: r.rate, qty: r.qty, nights: r.nights);
    } else {
      c.updateLine(line.id, description: r.description, rate: r.rate, qty: r.qty, nights: r.nights);
    }
  }

  Future<void> _payment(QuoteFormController c, QuotePayment p) async {
    final r = await QuotePaymentSheet.show(context, p);
    if (r != null) c.updatePayment(p.id, label: r.label, date: r.date, amount: r.amount);
  }

  Future<void> _newPayment(QuoteFormController c, QuotePayKind kind) async {
    final p = c.draftPayment(kind);
    if (p == null) return;
    final r = await QuotePaymentSheet.show(context, p);
    if (r != null) c.commitPayment(p.copyWith(label: r.label, date: r.date, amount: r.amount));
  }

  Future<void> _next(QuoteFormController c) async {
    if (_opening) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!c.validate()) {
      AppToast.info(StayQuoteStrings.fixForm);
      _showFirstError(c);
      return;
    }
    _opening = true;
    try {
      try {
        await c.saveNow();
      } catch (_) {}
      await Get.toNamed<dynamic>(AppRoutes.stayQuotationPreview, arguments: {'documentId': c.draft.value.documentId});
    } finally {
      _opening = false;
    }
  }

  void _showFirstError(QuoteFormController c) {
    final e = c.errors;
    final proforma = c.draft.value.kind == QuoteKind.proforma;
    final bad = <(GlobalKey, _Fold?)>[
      if (e.containsKey(QuoteFieldKeys.guestName)) (_guestKey, null),
      if (e.containsKey(QuoteFieldKeys.guestPhone)) (_guestKey, _Fold.guest),
      if (e.containsKey(QuoteFieldKeys.dates)) (_stayKey, null),
      if (e.containsKey(QuoteFieldKeys.lines)) (_itemsKey, null),
      if (e.containsKey(QuoteFieldKeys.total)) (_totalsKey, null),
      if (proforma && e.containsKey(QuoteFieldKeys.payments)) (_paymentsKey, _Fold.payments),
      if (e.containsKey(QuoteFieldKeys.discount) || e.containsKey(QuoteFieldKeys.gst)) (_discountKey, _Fold.discount),
      if (e.containsKey(QuoteFieldKeys.validTill)) (_dateKey, _Fold.date),
    ];
    if (bad.isEmpty) return;
    setState(() => _open.addAll([for (final o in bad) ?o.$2]));
    final target = bad.first.$1;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = target.currentContext;
      if (!mounted || at == null) return;
      Scrollable.ensureVisible(at, alignment: 0.05, duration: const Duration(milliseconds: 250)).ignore();
    });
  }

  void _toggle(_Fold f) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _open.contains(f) ? _open.remove(f) : _open.add(f));
  }

  String _subtitle(QuoteFormController c) {
    final d = c.draft.value;
    final from = c.fromEnquiryGuest.value;
    if (from != null && d.reservation == null) return StayQuoteStrings.fromEnquiry(from);
    if (d.reservation == null && !c.kindNeedsOwnNumber) return StayQuoteStrings.numberOnDownload(c.numberHint);
    return d.guestName.isEmpty ? c.numberHint : '${c.numberHint} · ${d.guestName}';
  }

  String _title(QuoteDraft d) {
    final isNew = d.reservations.isEmpty;
    if (d.kind == QuoteKind.proforma) return isNew ? StayQuoteStrings.newProforma : StayQuoteStrings.editProforma;
    return isNew ? StayQuoteStrings.newQuotation : StayQuoteStrings.editQuotation;
  }

  Widget _err(String? text) => text == null ? const SizedBox.shrink() : Padding(padding: DS.insets(t: 4), child: Text(text, style: QuoteText.error));

  Widget _fold(_Fold f, String title, String value, Widget child, {Key? key, bool bad = false, bool divider = true}) => KeyedSubtree(
        key: key,
        child: QuoteFoldRow(
          key: ValueKey('quote_fold_${f.name}'),
          title: title,
          value: bad ? StayQuoteStrings.fixForm : value,
          bad: bad,
          divider: divider,
          open: _open.contains(f),
          onTap: () => _toggle(f),
          child: child,
        ),
      );

  Widget _typeBlock(QuoteFormController c, QuoteDraft d) => Padding(
        padding: DS.insets(l: 18, t: 8, r: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ToneSegmentControl(
            labels: const [StayQuoteStrings.typeQuotation, StayQuoteStrings.typeProforma],
            selected: d.kind == QuoteKind.proforma ? 1 : 0,
            tone: ListingTone.indigo,
            onTap: (i) => c.setKind(i == 1 ? QuoteKind.proforma : QuoteKind.quotation),
          ),
          if (c.kindNeedsOwnNumber)
            Container(
              margin: DS.insets(t: 10),
              padding: DS.sym(h: 12, v: 9),
              decoration: BoxDecoration(color: StayLook.amberSoft, borderRadius: DS.circular(14)),
              child: Text(StayQuoteStrings.proformaOwnNumber, style: QuoteText.small.copyWith(color: StayLook.amberText)),
            ),
        ]),
      );

  Widget _guest(QuoteFormController c, QuoteDraft d) {
    final extra = [d.guestPhone.trim(), d.bookedBy.trim()].where((s) => s.isNotEmpty).join(' · ');
    return QuoteCard(
      key: _guestKey,
      title: StayQuoteStrings.guest,
      bad: c.errors.containsKey(QuoteFieldKeys.guestName) || c.errors.containsKey(QuoteFieldKeys.guestPhone),
      chip: QuoteChipTap(label: StayQuoteStrings.fromEnquiryChip, soft: true, on: d.enquiryId != null, onTap: () => _pickEnquiry(c)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PillField(
          tone: ListingTone.indigo,
          controller: _name,
          label: StayQuoteStrings.guestName,
          requiredMark: true,
          maxLength: QuoteLimits.guestName,
          counterText: '',
          errorText: c.errors[QuoteFieldKeys.guestName],
          textCapitalization: TextCapitalization.words,
          inputFormatters: noEmojiInputFormatters,
          onChanged: c.setGuestName,
        ),
        Gap.v(6),
        _fold(
          _Fold.guest,
          StayQuoteStrings.phoneAndBooked,
          extra.isEmpty ? StayQuoteStrings.optional : extra,
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PillField(
              tone: ListingTone.indigo,
              controller: _phone,
              label: StayQuoteStrings.phone,
              hint: StayQuoteStrings.optional,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')), LengthLimitingTextInputFormatter(QuoteLimits.guestPhone), QuoteGuestPhone.limit],
              errorText: c.errors[QuoteFieldKeys.guestPhone],
              onChanged: c.setGuestPhone,
            ),
            PillField(
              tone: ListingTone.indigo,
              controller: _booked,
              label: StayQuoteStrings.bookedBy,
              hint: StayQuoteStrings.optional,
              maxLength: QuoteLimits.bookedBy,
              counterText: '',
              inputFormatters: noEmojiInputFormatters,
              onChanged: c.setBookedBy,
              firstLabel: false,
            ),
          ]),
          bad: c.errors.containsKey(QuoteFieldKeys.guestPhone),
        ),
      ]),
    );
  }

  static String _mealSub(QuoteMeal m) => switch (m) {
        QuoteMeal.ep => StayQuoteStrings.mealEpSub,
        QuoteMeal.cp => StayQuoteStrings.mealCpSub,
        QuoteMeal.map => StayQuoteStrings.mealMapSub,
        QuoteMeal.ap => StayQuoteStrings.mealApSub,
        QuoteMeal.none => '',
      };

  static String? _mealName(QuoteMeal m) => switch (m) {
        QuoteMeal.ep => StayQuoteStrings.mealEp,
        QuoteMeal.cp => StayQuoteStrings.mealCp,
        QuoteMeal.map => StayQuoteStrings.mealMap,
        QuoteMeal.ap => StayQuoteStrings.mealAp,
        QuoteMeal.none => null,
      };

  Widget _stay(QuoteFormController c, QuoteDraft d) {
    const meals = [QuoteMeal.ep, QuoteMeal.cp, QuoteMeal.map, QuoteMeal.ap];
    final n = d.nights;
    final a = d.checkIn;
    final b = d.checkOut;
    return QuoteCard(
      key: _stayKey,
      title: StayQuoteStrings.stay,
      bad: c.errors.containsKey(QuoteFieldKeys.dates),
      chip: n > 0
          ? StaySoftChip(label: StayQuoteStrings.nights(n), bg: StayLook.indigoSoft, fg: StayLook.indigoText)
          : Text(StayQuoteStrings.optional, style: QuoteText.small),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: PillPickerField(
              tone: ListingTone.indigo,
              label: StayQuoteStrings.checkIn,
              value: a == null ? null : StayQuoteStrings.weekdayDayMonth(a),
              hint: StayQuoteStrings.pickDates,
              errorRing: c.errors.containsKey(QuoteFieldKeys.dates),
              onTap: () => _pickStay(c),
            ),
          ),
          Gap.h(8),
          Expanded(
            child: PillPickerField(
              tone: ListingTone.indigo,
              label: StayQuoteStrings.checkOut,
              value: b == null ? null : StayQuoteStrings.weekdayDayMonth(b),
              hint: StayQuoteStrings.pickDates,
              errorRing: c.errors.containsKey(QuoteFieldKeys.dates),
              onTap: () => _pickStay(c),
            ),
          ),
        ]),
        _err(c.errors[QuoteFieldKeys.dates]),
        Gap.v(6),
        _fold(
          _Fold.stay,
          StayQuoteStrings.guestsAndMeal,
          StayQuoteStrings.guestsValue(d.adults, d.kids, d.rooms, _mealName(d.meal)),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: StepperField(tone: ListingTone.indigo, label: StayQuoteStrings.adults, value: d.adults, min: 1, max: QuoteLimits.maxPeople, onChanged: c.setAdults)),
              Gap.h(8),
              Expanded(child: StepperField(tone: ListingTone.indigo, label: StayQuoteStrings.kids, value: d.kids, min: 0, max: QuoteLimits.maxPeople, onChanged: c.setKids)),
            ]),
            Gap.v(6),
            Row(children: [
              Expanded(child: StepperField(tone: ListingTone.indigo, label: StayQuoteStrings.rooms, value: d.rooms, min: 0, max: QuoteLimits.maxPeople, onChanged: c.setRooms)),
              Gap.h(8),
              const Expanded(child: SizedBox.shrink()),
            ]),
            FieldLabel(StayQuoteStrings.mealPlan),
            SegmentPills(
              tone: ListingTone.indigo,
              columns: 4,
              height: 44,
              labels: const [StayQuoteStrings.mealEp, StayQuoteStrings.mealCp, StayQuoteStrings.mealMap, StayQuoteStrings.mealAp],
              selected: d.meal == QuoteMeal.none ? null : meals.indexOf(d.meal),
              onTap: (i) => c.setMeal(meals[i]),
            ),
            Padding(
              padding: DS.insets(t: 4),
              child: Row(children: [
                for (var i = 0; i < meals.length; i++) ...[
                  if (i > 0) Gap.h(10),
                  Expanded(child: Text(_mealSub(meals[i]), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: QuoteText.small)),
                ],
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _items(QuoteFormController c, QuoteDraft d) => QuoteCard(
        key: _itemsKey,
        title: StayQuoteStrings.items,
        requiredMark: true,
        bad: c.errors.containsKey(QuoteFieldKeys.lines),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final l in d.lines) QuoteLineCard(line: l, onEdit: () => _line(c, line: l), onRemove: () => c.removeLine(l.id)),
          if (c.canAddLine) ...[
            Gap.v(8),
            QuoteChipLine(children: [
              QuoteChipTap(label: StayQuoteStrings.quickRoomChip, onTap: () => _line(c, preset: StayQuoteStrings.quickRoomText)),
              QuoteChipTap(label: StayQuoteStrings.quickExtraChip, onTap: () => _line(c, preset: StayQuoteStrings.quickExtra)),
              QuoteChipTap(label: StayQuoteStrings.quickBreakfastChip, onTap: () => _line(c, preset: StayQuoteStrings.quickBreakfast)),
              QuoteChipTap(label: StayQuoteStrings.quickPackageChip, onTap: () => _line(c, preset: StayQuoteStrings.quickPackage)),
            ]),
            Gap.v(8),
            StayPill(label: StayQuoteStrings.addLine, kind: StayPillKind.outline, expand: true, onTap: () => _line(c)),
          ],
          _err(c.errors[QuoteFieldKeys.lines]),
        ]),
      );

  Widget _totals(QuoteFormController c, QuoteDraft d) {
    final t = c.totals;
    if (d.lines.isEmpty && !c.errors.containsKey(QuoteFieldKeys.total)) return SizedBox.shrink(key: _totalsKey);
    final breakdown = t.discount > 0 || t.hasGst || t.roundOffPaise != 0;
    return QuoteCard(
      key: _totalsKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (breakdown) QuoteSumRow(label: StayQuoteStrings.subtotal, value: QuoteMoney.inr(t.subtotal)),
        if (t.discount > 0) QuoteSumRow(label: StayQuoteStrings.discount, value: QuoteMoney.minusInr(t.discount)),
        if (t.hasGst) ...[
          QuoteSumRow(label: StayQuoteStrings.taxable, value: QuoteMoney.inr(t.taxable)),
          QuoteSumRow(label: StayQuoteStrings.gstPercent(QuoteMoney.bpText(t.gstBp)), value: QuoteMoney.inrPaise(t.gstPaise)),
        ],
        if (t.roundOffPaise != 0) QuoteSumRow(label: StayQuoteStrings.roundOff, value: QuoteMoney.signedPaise(t.roundOffPaise)),
        QuoteSumRow(label: StayQuoteStrings.total, value: QuoteMoney.inr(t.total), strong: true),
        Text(QuoteWords.rupees(t.total), style: QuoteText.small),
        _err(c.errors[QuoteFieldKeys.total]),
      ]),
    );
  }

  String _discountValue(QuoteFormController c) {
    final t = c.totals;
    final parts = [
      if (c.draft.value.discount > 0) StayQuoteStrings.discountValue(QuoteMoney.inr(c.draft.value.discount)),
      if (t.hasGst) StayQuoteStrings.gstPercent(QuoteMoney.bpText(t.gstBp)),
    ];
    return parts.isEmpty ? StayQuoteStrings.none : parts.join(' · ');
  }

  Widget _discountBody(QuoteFormController c) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: PillField(
              tone: ListingTone.indigo,
              controller: _discount,
              label: StayQuoteStrings.discount,
              prefixText: QuoteMoney.fieldPrefix,
              keyboardType: TextInputType.number,
              errorText: c.errors[QuoteFieldKeys.discount],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              onChanged: (v) => c.setDiscount(int.tryParse(v) ?? 0),
            ),
          ),
          if (c.gstAllowed) ...[
            Gap.h(8),
            Expanded(
              child: PillField(
                tone: ListingTone.indigo,
                controller: _gst,
                label: StayQuoteStrings.gst,
                hint: StayQuoteStrings.yourRate,
                suffixText: StayQuoteStrings.percentSuffix,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                errorText: c.errors[QuoteFieldKeys.gst],
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(5)],
                onChanged: c.setGstText,
              ),
            ),
          ],
        ]),
        if (!c.gstAllowed)
          InkWell(
            onTap: () => _openBusiness(c),
            child: Padding(padding: DS.sym(v: 8), child: Text(StayQuoteStrings.gstHint, style: QuoteText.label.copyWith(color: DesignColors.primary))),
          ),
      ]);

  Widget _paymentsBody(QuoteFormController c, QuoteDraft d) {
    final t = c.totals;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final p in d.payments)
        InkWell(
          onTap: () => _payment(c, p),
          child: Padding(
            padding: DS.sym(v: 6),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.label, style: QuoteText.head),
                  Text(StayQuoteStrings.dayMonthYear(p.date), style: QuoteText.small),
                ]),
              ),
              Text(QuoteMoney.inr(p.amount), style: QuoteText.amount),
              QuoteIconTap(icon: Icons.close_rounded, label: StayQuoteStrings.remove, onTap: () => c.removePayment(p.id)),
            ]),
          ),
        ),
      if (c.canAddPayment)
        QuoteChipLine(children: [
          for (final (k, label) in const [
            (QuotePayKind.advance, StayQuoteStrings.payAdvance),
            (QuotePayKind.bank, StayQuoteStrings.payBank),
            (QuotePayKind.cash, StayQuoteStrings.payCash),
            (QuotePayKind.upi, StayQuoteStrings.payUpi),
          ])
            QuoteChipTap(label: label, onTap: () => _newPayment(c, k)),
        ]),
      Gap.v(8),
      QuoteSumRow(label: StayQuoteStrings.received, value: QuoteMoney.inr(t.received)),
      QuoteSumRow(label: StayQuoteStrings.balance, value: QuoteMoney.inr(t.balance), strong: true),
      Text(QuoteWords.rupees(t.balance < 0 ? 0 : t.balance), style: QuoteText.small),
      _err(c.errors[QuoteFieldKeys.payments]),
    ]);
  }

  Widget _noteBody(QuoteFormController c) => PillField(
        tone: ListingTone.indigo,
        controller: _note,
        label: StayQuoteStrings.noteForGuest,
        hint: StayQuoteStrings.optional,
        maxLines: 4,
        minLines: 2,
        maxLength: QuoteLimits.note,
        counterText: '',
        inputFormatters: noEmojiInputFormatters,
        onChanged: c.setNote,
      );

  Widget _termsBody(QuoteFormController c, QuoteDraft d) {
    final b = c.business.value;
    Widget block({required String toggle, required bool on, required ValueChanged<bool> set, required String saved, required String fieldLabel, required TextEditingController ctl, required int max, required ValueChanged<String> onText}) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ToggleRow(tone: ListingTone.indigo, label: toggle, value: on, onChanged: set),
          if (on)
            Text(saved.isEmpty ? StayQuoteStrings.noSavedText : saved.replaceAll('\n', ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: QuoteText.small)
          else ...[
            PillField(tone: ListingTone.indigo, controller: ctl, label: fieldLabel, maxLines: 6, minLines: 3, maxLength: max, counterText: '', inputFormatters: noEmojiInputFormatters, onChanged: onText),
            Text(StayQuoteStrings.docOnly, style: QuoteText.small),
          ],
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      block(
        toggle: StayQuoteStrings.useSavedTerms,
        on: d.useSavedTerms,
        set: (v) {
          c.setUseSavedTerms(v);
          _terms.text = c.draft.value.termsText;
        },
        saved: b.termsText,
        fieldLabel: StayQuoteStrings.termsForDoc,
        ctl: _terms,
        max: QuoteLimits.terms,
        onText: c.setTermsText,
      ),
      Divider(height: DS.s(24), thickness: DS.s(1), color: StayLook.rowLine),
      block(
        toggle: StayQuoteStrings.useSavedCancellation,
        on: d.useSavedCancellation,
        set: (v) {
          c.setUseSavedCancellation(v);
          _cancel.text = c.draft.value.cancellationText;
        },
        saved: b.cancellationText,
        fieldLabel: StayQuoteStrings.cancellationForDoc,
        ctl: _cancel,
        max: QuoteLimits.cancellation,
        onText: c.setCancellationText,
      ),
    ]);
  }

  Widget _dateBody(QuoteFormController c, QuoteDraft d) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: PillPickerField(tone: ListingTone.indigo, label: StayQuoteStrings.date, value: StayQuoteStrings.dayMonth(d.date), onTap: () => _pickDate(c, valid: false)),
        ),
        if (d.kind == QuoteKind.quotation) ...[
          Gap.h(8),
          Expanded(
            child: PillPickerField(
              tone: ListingTone.indigo,
              label: StayQuoteStrings.validTill,
              value: StayQuoteStrings.dayMonth(d.validTill),
              errorText: c.errors[QuoteFieldKeys.validTill],
              onTap: () => _pickDate(c, valid: true),
            ),
          ),
        ],
      ]);

  Widget _optional(QuoteFormController c, QuoteDraft d) {
    final proforma = d.kind == QuoteKind.proforma;
    final e = c.errors;
    final t = c.totals;
    final note = d.note.trim();
    return QuoteCard(
      padding: DS.sym(h: 14, v: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (proforma)
          _fold(
            _Fold.payments,
            StayQuoteStrings.paymentsReceived,
            d.payments.isEmpty ? StayQuoteStrings.none : StayQuoteStrings.paymentsValue(QuoteMoney.inr(t.received), QuoteMoney.inr(t.balance)),
            _paymentsBody(c, d),
            key: _paymentsKey,
            bad: e.containsKey(QuoteFieldKeys.payments),
            divider: false,
          ),
        _fold(
          _Fold.discount,
          StayQuoteStrings.discountAndGst,
          _discountValue(c),
          _discountBody(c),
          key: _discountKey,
          bad: e.containsKey(QuoteFieldKeys.discount) || e.containsKey(QuoteFieldKeys.gst),
          divider: proforma,
        ),
        _fold(_Fold.note, StayQuoteStrings.noteForGuest, note.isEmpty ? StayQuoteStrings.optional : note.replaceAll('\n', ' '), _noteBody(c)),
        _fold(
          _Fold.terms,
          StayQuoteStrings.termsTitle,
          d.useSavedTerms && d.useSavedCancellation ? StayQuoteStrings.mySavedText : StayQuoteStrings.changedForDoc,
          _termsBody(c, d),
        ),
        _fold(
          _Fold.date,
          proforma ? StayQuoteStrings.date : StayQuoteStrings.dateAndValidity,
          proforma ? StayQuoteStrings.dayMonth(d.date) : StayQuoteStrings.dateValue(d.date, d.validTill),
          _dateBody(c, d),
          key: _dateKey,
          bad: e.containsKey(QuoteFieldKeys.validTill),
        ),
      ]),
    );
  }

  Widget _bar(QuoteFormController c) {
    final d = c.draft.value;
    final t = c.totals;
    final proforma = d.kind == QuoteKind.proforma;
    return Container(
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(22))),
        boxShadow: DS.shadows(Ink3D.topEdge),
      ),
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(14), MediaQuery.paddingOf(context).bottom + DS.s(12)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(proforma ? StayQuoteStrings.balance : StayQuoteStrings.total, style: QuoteText.small),
            FittedBox(fit: BoxFit.scaleDown, child: Text(QuoteMoney.inr(proforma ? t.balance : t.total), maxLines: 1, style: QuoteText.total)),
          ]),
        ),
        Gap.h(10),
        Expanded(child: PrimaryButton(label: StayQuoteStrings.preview, compact: true, onPressed: () => _next(c))),
      ]),
    );
  }

  Widget _frame(String title, String? subtitle, Widget body) => Scaffold(
        resizeToAvoidBottomInset: false,
        body: OwnerPlainFrame(title: title, subtitle: subtitle, showIcons: false, onBack: () => Navigator.maybePop(context), child: body),
      );

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) {
      return _frame(
        StayQuoteStrings.newQuotation,
        null,
        Padding(padding: DS.all(18), child: const Align(alignment: Alignment.topCenter, child: SkeletonFormCard())),
      );
    }
    return Obx(() {
      final d = c.draft.value;
      c.errors.length;
      c.business.value;
      return _frame(
        _title(d),
        _subtitle(c),
        Column(children: [
          Expanded(
            child: KeyboardShield(
              child: SingleChildScrollView(
                padding: DS.insets(b: 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _typeBlock(c, d),
                  _guest(c, d),
                  _stay(c, d),
                  _items(c, d),
                  _totals(c, d),
                  _optional(c, d),
                ]),
              ),
            ),
          ),
          KeyboardDock(safeArea: false, child: _bar(c)),
        ]),
      );
    });
  }
}
