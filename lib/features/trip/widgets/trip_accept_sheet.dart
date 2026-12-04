import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_trip_replies.dart';
import '../../../models/browse_item.dart';
import '../../../utils/app_toast.dart';
import '../controllers/trip_enquiry_controller.dart';
import '../models/trip_enquiry_model.dart';
import '../models/trip_offer_model.dart';
import '../trip_strings.dart';
import '../utils/trip_format.dart';
import 'trip_sheet_frame.dart';

class TripAcceptSheet extends StatefulWidget {
  const TripAcceptSheet._({required this.enquiry, required this.offer, this.replaceEnquiryId});

  final TripEnquiryModel enquiry;
  final TripOfferModel offer;
  final String? replaceEnquiryId;

  static Future<bool> show(
    BuildContext context, {
    required TripEnquiryModel enquiry,
    required TripOfferModel offer,
    String? replaceEnquiryId,
  }) async {
    final ok = await TripSheetFrame.show<bool>(
        context, TripAcceptSheet._(enquiry: enquiry, offer: offer, replaceEnquiryId: replaceEnquiryId));
    return ok == true;
  }

  @override
  State<TripAcceptSheet> createState() => _TripAcceptSheetState();
}

class _TripAcceptSheetState extends State<TripAcceptSheet> {
  bool _tell = true;
  bool _busy = false;
  String? _error;

  bool get _revised => widget.offer.isRevised;

  Future<void> _submitRevised() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ctrl = TripEnquiryController.to;
    final res = await ctrl.acceptRevised(widget.enquiry.id, widget.offer.id);
    if (!mounted) return;
    if (res != null) {
      AppToast.success(TripStrings.newPriceAccepted);
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = ctrl.lastErrorMessage;
    });
  }

  Future<void> _submit() async {
    if (_revised) return _submitRevised();
    if (_busy) return;
    setState(() => _busy = true);
    final ctrl = TripEnquiryController.to;
    String? replaceId = widget.replaceEnquiryId;
    try {
      while (true) {
        final res = await ctrl.accept(
          widget.enquiry.id,
          widget.offer.id,
          closeOthers: _tell,
          replaceEnquiryId: replaceId,
        );
        if (res != null) {
          if (mounted) Navigator.of(context).pop(true);
          return;
        }
        final conflict = ctrl.lastConflict;
        if (conflict != null && conflict.enquiryId != replaceId && mounted) {
          final replace = await _askReplace(conflict.listingName);
          if (replace != true) return;
          replaceId = conflict.enquiryId;
          continue;
        }
        final fresh = await ctrl.refreshOne(widget.enquiry.id);
        if (fresh != null && fresh.openOffer?.id != widget.offer.id && mounted) Navigator.of(context).pop(false);
        return;
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _askReplace(String name) {
    final d = widget.enquiry.day;
    final label = d == null ? TripStrings.dates : TripStrings.night(d);
    final offer = widget.offer;
    return Dialog3D.show<bool>(
      context,
      builder: (ctx) => Dialog3D(
        tone: _tone,
        art: ListingArt.bed,
        title: TripStrings.replaceNight(label, name),
        body: TripStrings.replaceTold(name),
        content: ReplySummaryStrip(
          tone: _tone,
          title: widget.enquiry.listingName,
          subtitle: label,
          value: BrowseItem.inr(offer.total),
          margin: EdgeInsets.zero,
        ),
        secondaryLabel: TripStrings.keep,
        onSecondary: () => Navigator.pop(ctx, false),
        primaryLabel: TripStrings.replace,
        onPrimary: () => Navigator.pop(ctx, true),
      ),
    );
  }

  static final ListingTone _tone = ListingTone.indigo;

  @override
  Widget build(BuildContext context) {
    final offer = widget.offer;
    final enq = widget.enquiry;
    final cin = offer.checkIn ?? enq.checkIn;
    final cout = offer.checkOut ?? enq.checkOut;
    final dates = cin == null || cout == null ? null : TripFormat.dayMonthRange(cin, cout);
    final nights = offer.nights;
    final rows = <Widget>[
      TripSheetBox(children: [
        KeyValueRow(label: TripStrings.stay, value: enq.listingName, divider: false),
        if (dates != null) KeyValueRow(label: TripStrings.dates, value: nights > 0 ? '$dates · ${TripStrings.nights(nights)}' : dates, divider: false),
        KeyValueRow(label: TripStrings.total, value: BrowseItem.inr(offer.total), big: true, divider: false),
      ]),
    ];
    if (_revised) {
      final old = offer.oldTotal ?? enq.agreedTotalLocked;
      return TripSheetFrame(
        tone: _tone,
        large: true,
        size: SheetSize.hug,
        title: TripStrings.acceptNewPriceQ,
        description: old == null ? null : TripStrings.acceptNewPriceBody(BrowseItem.inr(old), BrowseItem.inr(offer.total)),
        footnote: TripStrings.stayPayLine,
        footer: GradientPillButton(tone: _tone, label: TripStrings.acceptNewPrice, loading: _busy, onTap: _busy ? null : _submit),
        children: [
          ...rows,
          if (_error != null)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(10)),
              child: Text(_error!, maxLines: 3, overflow: TextOverflow.ellipsis, style: FieldMessage.errorStyle),
            ),
        ],
      );
    }
    return TripSheetFrame(
      tone: _tone,
      large: true,
      size: SheetSize.hug,
      title: TripStrings.acceptQuestion,
      footnote: TripStrings.stayPayLine,
      footer: GradientPillButton(tone: _tone, label: TripStrings.acceptOffer, loading: _busy, onTap: _busy ? null : _submit),
      children: [
        ...rows,
        Gap.v(6),
        CheckRow(tone: _tone, value: _tell, label: TripStrings.tellOtherStays, onChanged: _busy ? null : (v) => setState(() => _tell = v)),
      ],
    );
  }
}
