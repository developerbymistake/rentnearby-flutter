import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_trip_replies.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../config/error_messages.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/dates/outing_travel.dart';
import '../../outings/dates/people_sheet.dart';
import '../../outings/dates/stay_ask_strings.dart';
import '../../outings/dates/travel_details_gate.dart';
import '../../outings/dates/travel_refusals.dart';
import '../../outings/dates/travel_strings.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_nav.dart';
import '../../stay/models/stay_nearby_model.dart';
import '../controllers/trip_enquiry_controller.dart';
import '../controllers/trip_supply_controller.dart';
import '../data/trip_enquiry_repository.dart';
import '../data/trip_travel_repository.dart';
import '../models/trip_enquiry_model.dart';
import '../trip_strings.dart';
import '../utils/trip_clock.dart';
import '../utils/trip_enquiry_rules.dart';
import '../widgets/trip_send_result_sheet.dart';
import '../widgets/trip_sheet_frame.dart';
import '../widgets/trip_step_full_sheet.dart';

/// Ask for a quote (frames 14h CASE A, 14j CASE B): check-in and check-out from the trip dates (or one night of Night by
/// night), people from the trip (tap to change, saved through `PUT /trips/{id}/travel`), the text the owner gets.
class TripStayEnquirySheet {
  static Future<TripEnquiryBatch?> show(
    BuildContext context, {
    required OutingTravel travel,
    required StayNearbyModel stay,
    required DateTime checkIn,
    required DateTime checkOut,
  }) async {
    final batch = await TripSheetFrame.show<TripEnquiryBatch>(
      context,
      StayAskBody(travel: travel, stay: stay, checkIn: checkIn, checkOut: checkOut),
    );
    if (batch == null) {
      final full = TripEnquiryController.to.lastStepFull;
      if (full != null && context.mounted) await TripStepFullSheet.show(context, full);
      return null;
    }
    final left = batch.asksLeft;
    if (left != null) TripSupplyController.to.asksLeft.value = left;
    if (context.mounted) await TripSendResultSheet.show(context, batch: batch, names: {stay.id: stay.title});
    return batch;
  }
}

class StayAskBody extends StatefulWidget {
  const StayAskBody({super.key, required this.travel, required this.stay, required this.checkIn, required this.checkOut, this.travelRepo = const TripTravelRepository(), this.clock = DateTime.now});

  final OutingTravel travel;
  final StayNearbyModel stay;
  final DateTime checkIn;
  final DateTime checkOut;
  final TripTravelRepository travelRepo;
  final DateTime Function() clock;

  static const Key sendKey = ValueKey('stay_ask_send');
  static const Key peopleKey = ValueKey('stay_ask_people');
  static const Key previewKey = ValueKey('stay_ask_preview');

  @override
  State<StayAskBody> createState() => _StayAskBodyState();
}

class _StayAskBodyState extends State<StayAskBody> {
  late OutingTravel _t = widget.travel;
  final String _clientRequestId = const Uuid().v4();
  bool _sending = false;
  bool _savingPeople = false;
  String? _limitLine;

  ListingTone get _tone => OutingLook.stays;

  int get _nights => TripClock.daysBetween(widget.checkIn, widget.checkOut);

  Future<void> _people() async {
    if (_savingPeople) return;
    final picked = await PeopleSheet.show(context, adults: _t.adults, children: _t.children, tone: _tone);
    if (picked == null || !mounted || (picked.adults == _t.adults && picked.children == _t.children)) return;
    setState(() => _savingPeople = true);
    final r = await widget.travelRepo.save(_t.tripId, version: _t.version, adults: picked.adults, children: picked.children, start: _t.start, end: _t.end);
    if (!mounted) return;
    setState(() {
      _savingPeople = false;
      final page = r.valueOrNull;
      if (page != null) _t = _t.withPage(page);
    });
    final f = r.failureOrNull;
    if (f != null) TravelRefusals.show(f, kind: _t.kind);
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _limitLine = null;
    });
    final c = TripEnquiryController.to;
    Future<TripEnquiryBatch?> call() =>
        c.sendEnquiry(_t.tripId, checkIn: widget.checkIn, checkOut: widget.checkOut, stayIds: [widget.stay.id], clientRequestId: _clientRequestId);
    final batch = await TravelDetailsGate.retryOnce(_t.tripId, TravelPurpose.stay, call, (b) => b == null && TravelDetailsGate.isDatesRequiredType(c.lastErrorType));
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (batch == null && c.lastErrorType == TripEnquiryErrorTypes.enquiryLimit) _limitLine = ErrorMessages.limitLine(c.lastWaitSeconds);
    });
    final type = c.lastErrorType;
    if (batch == null && (type == OutingErrorTypes.itemLockedByPlan || type == OutingErrorTypes.outingHidden || type == OutingErrorTypes.tripCompleted)) {
      TravelRefusals.show(OutingFailure.fromRefusal(type: type, status: 409), kind: _t.kind);
    }
    if (batch != null) {
      Navigator.pop(context, batch);
    } else if (c.lastStepFull != null) {
      Navigator.pop(context);
    }
  }

  Widget _field(String label, String value, {Key? key, VoidCallback? onTap}) => PillPickerField(
        key: key,
        tone: _tone,
        sublabel: label,
        value: value,
        trailing: onTap == null ? const SizedBox.shrink() : null,
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final places = [for (final p in _t.placeItems) p.name];
    final preview = TripEnquiryRules.stayPreview(
      city: _t.city.name,
      checkIn: widget.checkIn,
      checkOut: widget.checkOut,
      adults: _t.adults,
      children: _t.children,
      places: places,
    );
    final now = widget.clock().toUtc();
    final short = TripEnquiryRules.enquiryExpiry(_t.start ?? widget.checkIn, widget.checkIn, now).veryShortNotice;
    final limit = _limitLine;
    final asksLeft = TripSupplyController.to.asksLeft.value;
    return TripSheetFrame(
      tone: _tone,
      large: true,
      size: SheetSize.form,
      title: StayAskStrings.askTitle,
      description: widget.stay.title,
      footnote: StayAskStrings.footnote,
      endNote: asksLeft == null ? null : TripStrings.asksLeft(asksLeft),
      footer: GradientPillButton(
        key: StayAskBody.sendKey,
        tone: _tone,
        label: StayAskStrings.send(1),
        loading: _sending,
        enabled: limit == null && !_savingPeople,
        onTap: limit != null || _savingPeople ? null : _send,
      ),
      children: [
        FitOrWrapRow(
          spacing: 10,
          minChildWidth: 130,
          children: [
            _field(StayAskStrings.checkIn, TravelStrings.day(widget.checkIn)),
            _field(StayAskStrings.checkOut, TravelStrings.day(widget.checkOut)),
          ],
        ),
        Gap.v(10),
        FitOrWrapRow(
          spacing: 10,
          minChildWidth: 130,
          children: [
            _field(StayAskStrings.people, TravelStrings.people(_t.adults, _t.children),
                key: StayAskBody.peopleKey, onTap: _savingPeople || _sending || !_t.writable ? null : _people),
            _field(StayAskStrings.nights, TravelStrings.nights(_nights)),
          ],
        ),
        Gap.v(10),
        GreyPillBox(
          radius: DS.radius(18),
          padding: DS.insets(l: 16, t: 12, r: 16, b: 12),
          child: Semantics(
            container: true,
            label: '${StayAskStrings.sentToOwners}. $preview',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(StayAskStrings.sentToOwners, style: RepliesLook.section),
                SizedBox(height: DS.s(4)),
                Text(preview, key: StayAskBody.previewKey, style: Ink3D.text(13, FontWeight.w400, Ink3D.body, height: 1.5, letterSpacing: 0)),
              ],
            ),
          ),
        ),
        if (short) RepliesBanner(art: ListingArt.calendar, text: TripStrings.veryShortNotice, margin: EdgeInsets.only(top: DS.gv(12))),
        if (limit != null)
          RepliesBanner(art: ListingArt.clipboard, text: limit, margin: EdgeInsets.only(top: DS.gv(12))),
      ],
    );
  }
}
