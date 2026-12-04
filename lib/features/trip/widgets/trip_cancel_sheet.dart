import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_trip_replies.dart';
import 'package:flutter/services.dart';
import '../../../models/browse_item.dart';
import '../utils/trip_format.dart';
import '../../../utils/input_formatters.dart';
import '../controllers/trip_enquiry_controller.dart';
import '../models/trip_enquiry_model.dart';
import '../trip_constants.dart';
import '../trip_strings.dart';
import '../utils/trip_enquiry_rules.dart';
import 'trip_sheet_frame.dart';

class _Copy {
  static const String tellGuest = 'Check-in is today or past. Call the guest too.';
  static const String ownerPayLine = 'Payment is between you and the guest. Bakhli does not take payment.';
}

class TripCancelSheet {
  static Future<bool> show(BuildContext context, {required TripEnquiryModel enquiry, required bool ownerSide}) async {
    final done = await TripSheetFrame.show<bool>(context, _CancelBody(enquiry: enquiry, ownerSide: ownerSide));
    return done == true;
  }
}

class _CancelBody extends StatefulWidget {
  final TripEnquiryModel enquiry;
  final bool ownerSide;

  const _CancelBody({required this.enquiry, required this.ownerSide});

  @override
  State<_CancelBody> createState() => _CancelBodyState();
}

class _CancelBodyState extends State<_CancelBody> {
  final _reason = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  bool get _pastCheckIn {
    final c = widget.enquiry.checkIn;
    if (c == null) return false;
    final today = TripEnquiryRules.todayIst(DateTime.now().toUtc());
    return !c.isAfter(today);
  }

  Future<void> _cancel() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final ok = await TripEnquiryController.to.cancel(
      widget.enquiry.id,
      reason: widget.ownerSide || !widget.enquiry.isTaxi ? _reason.text : null,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.enquiry;
    final owner = widget.ownerSide;
    final tone = ListingTone.indigo;
    final stay = !owner && !e.isTaxi;
    final who = owner ? (e.traveller.name ?? '') : e.listingName;
    final total = e.isTaxi ? (e.taxi?.agreedFare ?? e.agreedTotal) : e.agreedTotal;
    final a = e.checkIn;
    final b = e.checkOut;
    final dates = e.isTaxi || a == null || b == null ? e.datesLabel : TripFormat.dayMonthRange(a, b);
    if (owner) {
      return _ownerSheet(
        context,
        who: who.isEmpty ? e.listingName : who,
        line: [if (dates.isNotEmpty) dates, e.countLabel].join(' · '),
        amount: total != null && total > 0 ? BrowseItem.inr(total) : null,
      );
    }
    return TripSheetFrame(
      tone: tone,
      large: stay,
      art: stay ? null : ListingArt.calendar,
      size: SheetSize.hug,
      title: TripStrings.cancelBookingQuestion,
      description: e.isTaxi ? TripStrings.cancelDriverTold : TripStrings.cancelHostTold,
      footnote: e.isTaxi ? TripStrings.taxiPayLine : TripStrings.noPaymentLine,
      footer: _buttons(context, tone),
      children: [
        if (stay)
          TripSheetBox(children: [
            TripNameRow(name: who.isEmpty ? e.listingName : who, value: [if (dates.isNotEmpty) dates, e.countLabel].join(' · ')),
            if (total != null && total > 0) KeyValueRow(label: TripStrings.total, value: BrowseItem.inr(total), divider: false),
          ])
        else
          ReplySummaryStrip(
            tone: tone,
            title: who.isEmpty ? e.listingName : who,
            subtitle: [if (dates.isNotEmpty) dates, e.countLabel].join(' · '),
            value: total != null && total > 0 ? BrowseItem.inr(total) : '',
          ),
        if (stay) _reasonField(tone),
        if (_pastCheckIn)
          RepliesBanner(art: ListingArt.roundPushpin, text: TripStrings.tellHostBeforeLeaving, margin: EdgeInsets.only(top: DS.gv(14))),
      ],
    );
  }

  Widget _buttons(BuildContext context, ListingTone tone) => StackedActions(
        children: [
          GradientPillButton(tone: tone, label: TripStrings.cancelBooking, danger: true, loading: _saving, onTap: _saving ? null : _cancel),
          WhitePillButton(tone: tone, label: TripStrings.keepBooking, onTap: _saving ? null : () => Navigator.pop(context, false)),
        ],
      );

  Widget _ownerSheet(BuildContext context, {required String who, required String line, String? amount}) {
    final tone = ListingTone.indigo;
    return Sheet3D(
      tone: tone,
      grip: true,
      footnote: _Copy.ownerPayLine,
      footer: _buttons(context, tone),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ArtSheetBody(title: TripStrings.cancelBookingQuestion, art: ListingArt.calendar, body: TripStrings.cancelGuestTold),
          Gap.v(12),
          TripSheetBox(children: [_guestRow(who, line, amount)]),
          _reasonField(tone),
          if (_pastCheckIn) RepliesBanner(art: ListingArt.roundPushpin, text: _Copy.tellGuest, margin: EdgeInsets.only(top: DS.gv(14))),
          Gap.v(4),
        ],
      ),
    );
  }

  Widget _reasonField(ListingTone tone) => PillField(
        tone: tone,
        controller: _reason,
        label: TripStrings.reasonOptional,
        firstLabel: false,
        minLines: 1,
        maxLines: 3,
        textCapitalization: TextCapitalization.sentences,
        inputFormatters: [...noEmojiInputFormatters, LengthLimitingTextInputFormatter(TripConstants.cancelReasonMax)],
      );

  Widget _guestRow(String who, String line, String? amount) => Padding(
        padding: DS.sym(h: 4, v: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(who, style: Ink3D.text(14, FontWeight.w600, Ink3D.title)),
                  if (line.isNotEmpty) Text(line, style: Ink3D.text(12.5, FontWeight.w500, Ink3D.grey)),
                ],
              ),
            ),
            if (amount != null) ...[Gap.h(14), Text(amount, style: Ink3D.text(15, FontWeight.w700, Ink3D.title))],
          ],
        ),
      );
}
