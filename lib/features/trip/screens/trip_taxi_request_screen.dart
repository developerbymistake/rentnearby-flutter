import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/utils/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/dates/travel_details_gate.dart';
import '../../outings/dates/travel_refusals.dart';
import '../../outings/outing_look.dart';
import '../../outings/outing_nav.dart';
import '../../outings/outing_strings.dart';
import '../../rides/page/ride_page_strings.dart';
import '../controllers/trip_taxi_request_controller.dart';
import '../models/taxi_request_models.dart';
import '../trip_strings_taxi_request.dart';
import '../utils/taxi_request_errors.dart';
import '../utils/taxi_request_form.dart';
import '../utils/taxi_result.dart';
import '../widgets/hub/hub_art.dart';
import '../widgets/taxi_request/taxi_date_rows.dart';
import '../widgets/taxi_request/taxi_dates_strings.dart';
import '../widgets/taxi_request/your_places_card.dart';

enum TaxiRequestStep { pickup, sightseeing, drop, car }

/// Taxi request on dates (frames 14a-14e; event E12, E13) on the create-flow shell: one question per step, the CTA in
/// the dock. A plan asks pickup, sightseeing days, drop and car; an event asks only pickup and car.
class TripTaxiRequestScreen extends StatefulWidget {
  const TripTaxiRequestScreen({
    super.key,
    required this.controller,
    required this.tripId,
    required this.onSent,
    this.placeNames = const [],
    this.placesByDate = const {},
    this.onBack,
  });

  final TripTaxiRequestController controller;
  final String tripId;
  final void Function(TaxiRequest request) onSent;

  /// Names of the plan's places (case B); the switch shares them with the driver.
  final List<String> placeNames;

  /// Places of manual days, by date (shown under the date when shared).
  final Map<DateTime, List<String>> placesByDate;
  final VoidCallback? onBack;

  static const Key loadingKey = ValueKey('taxi_request_loading');
  static const Key retryKey = ValueKey('taxi_request_retry');
  static const Key skipSightseeingKey = ValueKey('taxi_no_sightseeing');
  static const Key summaryKey = ValueKey('taxi_request_card');
  static const Key hintKey = ValueKey('taxi_request_summary');

  @override
  State<TripTaxiRequestScreen> createState() => _TripTaxiRequestScreenState();
}

class _TripTaxiRequestScreenState extends State<TripTaxiRequestScreen> {
  TaxiRequestStep _step = TaxiRequestStep.pickup;
  bool _dropOther = false;
  bool _datesAsked = false;

  TripTaxiRequestController get _c => widget.controller;

  ListingTone get _tone => OutingLook.plan;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final r = await _c.loadPlaces(widget.tripId);
    if (!mounted) return;
    if (r case TaxiRefused(:final type) when type == OutingErrorTypes.taxiNotForRides) {
      AppToast.info(RidePageStrings.noTaxi);
      _leave();
      return;
    }
    if (r case TaxiRefused(:final type) when TravelDetailsGate.isDatesRequiredType(type) && !_datesAsked) {
      _datesAsked = true;
      final saved = await TravelDetailsGate.open(widget.tripId, TravelPurpose.taxi);
      if (!mounted) return;
      if (saved == true) {
        await _c.loadPlaces(widget.tripId);
      } else {
        _leave();
      }
    }
  }

  void _leave() => (widget.onBack ?? () => Get.back())();

  List<TaxiRequestStep> _steps(TaxiRequestForm f) =>
      f.isEvent ? const [TaxiRequestStep.pickup, TaxiRequestStep.car] : TaxiRequestStep.values;

  void _edit(TaxiRequestForm Function(TaxiRequestForm f) change) => _c.editForm(change);

  void _back(TaxiRequestForm? f) {
    final steps = f == null ? TaxiRequestStep.values : _steps(f);
    final i = steps.indexOf(_step);
    if (i > 0) {
      setState(() => _step = steps[i - 1]);
    } else {
      _leave();
    }
  }

  void _next(TaxiRequestForm f) {
    final steps = _steps(f);
    final i = steps.indexOf(_step);
    if (i >= 0 && i < steps.length - 1) setState(() => _step = steps[i + 1]);
  }

  Future<void> _send() async {
    var r = await _c.send();
    if (!mounted) return;
    if (r case TaxiRefused(:final type) when TravelDetailsGate.isDatesRequiredType(type)) {
      final saved = await TravelDetailsGate.open(widget.tripId, TravelPurpose.taxi);
      if (!mounted || saved != true) return;
      await _c.loadPlaces(widget.tripId);
      if (!mounted) return;
      r = await _c.send();
      if (!mounted) return;
    }
    await _handle(r);
  }

  Future<void> _handle(TaxiResult<TaxiRequest> r) async {
    switch (r) {
      case TaxiOk<TaxiRequest>(:final value):
        widget.onSent(value);
      case TaxiAlreadyActive<TaxiRequest>():
        final existing = _c.request.value;
        if (existing != null) {
          widget.onSent(existing);
        } else {
          AppToast.error(r.message ?? TripStringsTaxiRequest.sendFailed);
        }
      case TaxiLegacyActive<TaxiRequest>():
        await _askCancelLegacy();
      case TaxiRefused<TaxiRequest>(:final type) when type == 'PickupNotAvailable' || type == 'DropNotAvailable':
        final pickup = type == 'PickupNotAvailable';
        AppToast.error(r.message ?? (pickup ? TripStringsTaxiRequest.pickupGone : TripStringsTaxiRequest.dropGone));
        await _c.loadPlaces(widget.tripId);
        if (!mounted) return;
        setState(() {
          _dropOther = false;
          _step = pickup ? TaxiRequestStep.pickup : TaxiRequestStep.drop;
        });
      case TaxiRefused<TaxiRequest>(:final type, :final statusCode)
          when type == OutingErrorTypes.itemLockedByPlan || type == OutingErrorTypes.outingHidden || type == OutingErrorTypes.tripCompleted:
        TravelRefusals.show(OutingFailure.fromRefusal(type: type, status: statusCode));
      case TaxiRefused<TaxiRequest>(:final type) when type == OutingErrorTypes.taxiNotForRides:
        AppToast.info(RidePageStrings.noTaxi);
        _leave();
      case TaxiRefused<TaxiRequest>(:final type) when type == OutingErrorTypes.eventTooSoon:
        AppToast.error(TaxiFormCopy.eventTooSoon);
      case TaxiPaused<TaxiRequest>():
        break;
      case TaxiOffline<TaxiRequest>():
        AppToast.error(TripStringsTaxiRequest.offline);
      case TaxiPlanLocked<TaxiRequest>(:final message):
        AppToast.error(message ?? TripStringsTaxiRequest.sendFailed);
      case TaxiOverlap<TaxiRequest>(:final tripName):
        AppToast.error(TaxiRequestErrors.overlapMessage(tripName));
      case TaxiNoReadyDriver<TaxiRequest>():
        AppToast.error(TripStringsTaxiRequest.noReadyDriver);
      case TaxiAllDriversBusy<TaxiRequest>():
        AppToast.error(TripStringsTaxiRequest.allDriversBusy);
      case TaxiRefused<TaxiRequest>(:final type) when TaxiRequestErrors.isSeatsError(type):
        AppToast.error(TaxiRequestErrors.seatsMessage(type));
        await _c.loadPlaces(widget.tripId);
      case TaxiRefused<TaxiRequest>(:final type) when TaxiRequestErrors.isDayInPast(type) || type == OutingErrorTypes.sightseeingDatesInvalid:
        AppToast.error(TaxiRequestErrors.dayInPastMessage(type));
        await _c.loadPlaces(widget.tripId);
      case TaxiRefused<TaxiRequest>():
        ErrorMessages.show(r, fallback: TripStringsTaxiRequest.sendFailed);
      case TaxiFailed<TaxiRequest>(:final message):
        AppToast.error(message.isEmpty ? TripStringsTaxiRequest.sendFailed : message);
      default:
        AppToast.error(TripStringsTaxiRequest.sendFailed);
    }
  }

  Future<void> _askCancelLegacy() async {
    final cancelOld = await Dialog3D.show<bool>(
      context,
      builder: (ctx) => Dialog3D(
        tone: _tone,
        art: TravelIcon.taxi,
        title: TripStringsTaxiRequest.legacyTitle,
        body: TripStringsTaxiRequest.legacyBody,
        tight: true,
        secondaryKey: const ValueKey('taxi_legacy_keep'),
        secondaryLabel: TripStringsTaxiRequest.legacyKeep,
        secondaryNeutral: true,
        onSecondary: () => Navigator.pop(ctx, false),
        primaryKey: const ValueKey('taxi_legacy_cancel'),
        primaryLabel: TripStringsTaxiRequest.legacyCancel,
        onPrimary: () => Navigator.pop(ctx, true),
      ),
    );
    if (cancelOld != true || !mounted) return;
    await _handle(await _c.cancelLegacyTaxi());
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final form = _c.form.value;
        final places = _c.places.value;
        final steps = form == null ? TaxiRequestStep.values : _steps(form);
        final index = steps.indexOf(_step).clamp(0, steps.length - 1).toInt();
        if (form != null && !steps.contains(_step)) _step = steps.first;
        return PopScope(
          canPop: index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _back(form);
          },
          child: CreateFlowScaffold(
            tone: _tone,
            title: TripStringsTaxiRequest.title,
            largeHeader: true,
            stepIndex: index,
            stepCount: form == null ? 0 : steps.length,
            onBack: () => _back(form),
            question: form == null || places == null ? null : _question(form, places),
            body: form == null || places == null ? _loading() : _body(form, places),
            footer: form == null || places == null ? const SizedBox.shrink() : _footer(form, places),
          ),
        );
      });

  Widget _loading() {
    if (_c.isBusy(TaxiAction.places) || !_c.hasFailed(TaxiAction.places)) {
      return Center(key: TripTaxiRequestScreen.loadingKey, child: KitDots(color: _tone.g2));
    }
    return Center(
      child: Padding(
        padding: DS.all(24),
        child: StateCard.error(
          key: TripTaxiRequestScreen.retryKey,
          title: TripStringsTaxiRequest.loadFailed,
          message: OutingStrings.failed,
          actionLabel: TripStringsTaxiRequest.retry,
          onAction: () => unawaited(_load()),
          layout: StateLayout.plain,
        ),
      ),
    );
  }

  Widget _question(TaxiRequestForm form, TaxiPickupPlaces places) {
    switch (_step) {
      case TaxiRequestStep.pickup:
        if (form.isEvent) {
          final at = places.eventAt;
          return QuestionBlock(
            tone: _tone,
            art: HubArt.yellowTaxi,
            title: OutingStrings.eventPickupTitle,
            sub: at == null
                ? TripStringsTaxiRequest.pickupSub
                : OutingStrings.eventPickupSub(places.eventPlace ?? places.city.name, TaxiDatesStrings.day(at.toLocal()), TaxiDatesStrings.time(at)),
          );
        }
        final d = form.pickupDate;
        return QuestionBlock(
          tone: _tone,
          art: HubArt.yellowTaxi,
          title: OutingStrings.pickupTitle,
          sub: form.pickupPast
              ? TripStringsTaxiRequest.pickupPassed
              : (d == null ? TripStringsTaxiRequest.pickupSub : OutingStrings.pickupSub(TaxiDatesStrings.day(d))),
        );
      case TaxiRequestStep.sightseeing:
        return QuestionBlock(tone: _tone, title: OutingStrings.taxiDaysTitle, sub: OutingStrings.taxiDaysSub);
      case TaxiRequestStep.drop:
        return QuestionBlock(
          tone: _tone,
          art: HubArt.yellowTaxi,
          title: TripStringsTaxiRequest.dropQuestion,
          sub: form.dropPast ? TripStringsTaxiRequest.dropPassed : TripStringsTaxiRequest.dropSub,
        );
      case TaxiRequestStep.car:
        return QuestionBlock(
          tone: _tone,
          art: HubArt.yellowTaxi,
          title: TripStringsTaxiRequest.carQuestion,
          sub: TripStringsTaxiRequest.setFromTravellers(places.travellers),
        );
    }
  }

  Widget _body(TaxiRequestForm form, TaxiPickupPlaces places) {
    final content = switch (_step) {
      TaxiRequestStep.pickup => _pickupStep(form, places),
      TaxiRequestStep.sightseeing => _sightseeingStep(form, places),
      TaxiRequestStep.drop => _dropStep(form, places),
      TaxiRequestStep.car => _carStep(form, places),
    };
    return FlowBody(
      key: ValueKey('taxi_step_${_step.name}'),
      children: [
        if (_c.paused.value) ...[
          InfoNote(key: const ValueKey('taxi_request_paused'), text: TripStringsTaxiRequest.paused, tone: _tone),
          Gap.v(14),
        ],
        ...content,
      ],
    );
  }

  Widget _art(String asset) => RowArtTile(art: asset, tone: _tone);

  Widget _thumb() => Container(
        width: DS.s(48),
        height: DS.s(48),
        decoration: BoxDecoration(gradient: _tone.gradient, borderRadius: DS.circular(14)),
        child: Center(child: Art3D(asset: ListingArt.roundPushpin, size: 30, shadowAlpha: 0.2)),
      );

  List<Widget> _pickupStep(TaxiRequestForm form, TaxiPickupPlaces places) => [
        ChoiceRadioCard(
          key: const ValueKey('taxi_pickup_yes'),
          tone: _tone,
          title: TripStringsTaxiRequest.pickupYes,
          sub: TaxiDatesStrings.pickupYesSub,
          leading: _art(ListingArt.taxi),
          selected: form.pickupOn,
          onTap: form.pickupPast ? null : () => _edit((f) => f.setPickupOn(true)),
        ),
        ChoiceRadioCard(
          key: const ValueKey('taxi_pickup_no'),
          tone: _tone,
          title: TripStringsTaxiRequest.pickupNo,
          sub: form.isEvent ? TaxiDatesStrings.eventPickupNoSub : TaxiDatesStrings.pickupNoSub,
          leading: _art(ListingArt.backpack),
          selected: !form.pickupOn,
          onTap: () => _edit((f) => f.setPickupOn(false)),
        ),
        if (form.pickupOn) ...[
          TipsTitle(TripStringsTaxiRequest.choosePickupLabel),
          if (places.pickup.isEmpty)
            _EmptyPickup(city: places.city.name, tone: _tone, onSkip: () => _edit((f) => f.setPickupOn(false)))
          else
            for (final p in places.pickup)
              ChoiceRadioCard(
                key: ValueKey('taxi_pickup_${p.cityKey}'),
                tone: _tone,
                title: p.name,
                sub: TaxiDatesStrings.hubLine(p.drivers),
                leading: _thumb(),
                selected: form.pickupCityKey == p.cityKey,
                onTap: () => _edit((f) => f.choosePickup(p.cityKey)),
              ),
        ],
      ];

  List<Widget> _sightseeingStep(TaxiRequestForm form, TaxiPickupPlaces places) {
    final shared = form.sharePlaces && places.placesCount > 0;
    final rows = TaxiDateRow.of(form.tripDates, isPast: form.isPast, placesByDate: shared ? widget.placesByDate : const {});
    return [
      if (places.placesCount > 0)
        YourPlacesCard(
          tone: _tone,
          names: widget.placeNames,
          count: places.placesCount,
          on: form.sharePlaces,
          onChanged: (v) => _edit((f) => f.setSharePlaces(v)),
        ),
      TaxiDateRows(
        tone: _tone,
        rows: rows,
        selected: form.sightseeingOn ? form.dates : const {},
        onToggle: (d) => _edit((f) => f.toggleDate(d)),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: Tap3D(
          key: TripTaxiRequestScreen.skipSightseeingKey,
          label: OutingStrings.noSightseeingTaxi,
          onTap: () {
            _edit((f) => f.setSightseeingOn(false));
            _next(form);
          },
          child: Padding(
            padding: DS.sym(v: 10),
            child: Text(OutingStrings.noSightseeingTaxi, style: Ink3D.text(14, FontWeight.w700, _tone.text, letterSpacing: 0)),
          ),
        ),
      ),
    ];
  }

  bool _dropNeedsPick(TaxiRequestForm form) => form.dropOn && (!form.dropIsSameAsPickup || _dropOther);

  List<Widget> _dropStep(TaxiRequestForm form, TaxiPickupPlaces places) {
    final other = _dropNeedsPick(form);
    final chosen = form.dropSame ? null : form.dropCityKey;
    return [
      ChoiceRadioCard(
        key: const ValueKey('taxi_drop_yes'),
        tone: _tone,
        title: TripStringsTaxiRequest.dropYes,
        sub: form.dropDate == null ? null : TaxiDatesStrings.day(form.dropDate!),
        leading: _art(ListingArt.taxi),
        selected: form.dropOn,
        onTap: form.dropPast ? null : () => _edit((f) => f.setDropOn(true)),
      ),
      ChoiceRadioCard(
        key: const ValueKey('taxi_drop_no'),
        tone: _tone,
        title: TripStringsTaxiRequest.dropNo,
        leading: _art(ListingArt.backpack),
        selected: !form.dropOn,
        onTap: () {
          setState(() => _dropOther = false);
          _edit((f) => f.setDropOn(false));
        },
      ),
      if (form.dropOn) ...[
        if (form.pickupOn) ...[
          Gap.v(8),
          ChoiceRadioCard(
            key: const ValueKey('taxi_drop_same'),
            tone: _tone,
            title: TripStringsTaxiRequest.sameAsPickup,
            sub: form.pickupPlace?.name,
            selected: !other,
            onTap: () {
              setState(() => _dropOther = false);
              _edit((f) => f.dropSameAsPickup());
            },
          ),
          ChoiceRadioCard(
            key: const ValueKey('taxi_drop_other'),
            tone: _tone,
            title: TripStringsTaxiRequest.chooseAnother,
            sub: TripStringsTaxiRequest.chooseAnotherSub,
            selected: other,
            onTap: () => setState(() => _dropOther = true),
          ),
        ],
        if (other || !form.pickupOn) ...[
          TipsTitle(TripStringsTaxiRequest.chooseDropLabel),
          if (places.drop.isEmpty)
            Padding(
              key: const ValueKey('taxi_drop_empty'),
              padding: DS.sym(h: 16, v: 20),
              child: Text(TripStringsTaxiRequest.noDropTitle, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, Ink3D.sub)),
            )
          else
            for (final p in places.drop)
              ChoiceRadioCard(
                key: ValueKey('taxi_drop_${p.cityKey}'),
                tone: _tone,
                title: p.name,
                sub: TaxiDatesStrings.hubLine(p.drivers),
                leading: _thumb(),
                selected: chosen == p.cityKey,
                onTap: () {
                  setState(() => _dropOther = false);
                  _edit((f) => f.chooseDrop(p.cityKey));
                },
              ),
        ],
      ],
    ];
  }

  List<Widget> _carStep(TaxiRequestForm form, TaxiPickupPlaces places) => [
        for (final s in places.seatOptions)
          ChoiceRadioCard(
            key: ValueKey('taxi_seat_$s'),
            tone: _tone,
            title: TripStringsTaxiRequest.seatsLabel(s),
            sub: TaxiDatesStrings.seatsUpTo(s),
            selected: form.seats == s,
            onTap: form.seatEnabled(s) ? () => _edit((f) => f.setSeats(s)) : null,
          ),
        TipsTitle(TripStringsTaxiRequest.yourRequest),
        TaxiSummaryCard(rows: _summaryRows(form, places)),
      ];

  List<(String, String, String)> _summaryRows(TaxiRequestForm form, TaxiPickupPlaces places) {
    const notNeeded = TripStringsTaxiRequest.notNeeded;
    final pickup = !form.pickupOn
        ? notNeeded
        : (form.pickupPlace == null
            ? TripStringsTaxiRequest.summaryChoosePickup
            : (form.isEvent || form.pickupDate == null ? form.pickupPlace!.name : TaxiDatesStrings.atDate(form.pickupPlace!.name, form.pickupDate!)));
    if (form.isEvent) {
      final at = places.eventAt;
      return [
        ('pickup', TripStringsTaxiRequest.pickupStep, pickup),
        ('drop', TripStringsTaxiRequest.dropStep, TaxiDatesStrings.eventPlace(places.eventPlace ?? places.city.name)),
        if (at != null) ('when', TaxiDatesStrings.rowWhen, TaxiDatesStrings.eventWhen(at)),
        ('car', TripStringsTaxiRequest.rowCar, TripStringsTaxiRequest.seatsLabel(form.seats)),
      ];
    }
    final drop = form.dropDate;
    final String dropText;
    if (!form.dropOn) {
      dropText = notNeeded;
    } else if (form.dropIsSameAsPickup) {
      dropText = drop == null ? TripStringsTaxiRequest.sameAsPickup : TaxiDatesStrings.sameAsPickupOn(drop);
    } else {
      final p = form.dropPlace;
      dropText = p == null ? TripStringsTaxiRequest.summaryChooseDrop : (drop == null ? p.name : TaxiDatesStrings.atDate(p.name, drop));
    }
    return [
      ('pickup', TripStringsTaxiRequest.pickupStep, pickup),
      ('sightseeing', TripStringsTaxiRequest.sightseeingStep, form.sightseeingActive ? TaxiDatesStrings.datesList(form.sightseeingDates) : notNeeded),
      if (form.sharePlaces && places.placesCount > 0) ('places', TaxiDatesStrings.rowPlaces, TaxiDatesStrings.placesShared(places.placesCount)),
      ('drop', TripStringsTaxiRequest.dropStep, dropText),
      ('car', TripStringsTaxiRequest.rowCar, TripStringsTaxiRequest.seatsLabel(form.seats)),
    ];
  }

  bool _canNext(TaxiRequestForm form) => switch (_step) {
        TaxiRequestStep.pickup => !form.pickupOn || form.pickupPlace != null,
        TaxiRequestStep.sightseeing => true,
        TaxiRequestStep.drop => !form.dropOn || (form.pickupOn ? (!_dropNeedsPick(form) || (!form.dropSame && form.dropPlace != null)) : form.dropPlace != null),
        TaxiRequestStep.car => false,
      };

  String? _hint(TaxiRequestForm form, TaxiPickupPlaces places) {
    switch (_step) {
      case TaxiRequestStep.pickup:
        if (!form.pickupOn || form.pickupPlace != null) return null;
        return places.pickup.isEmpty ? TripStringsTaxiRequest.summaryNoPickup : TripStringsTaxiRequest.summaryChoosePickup;
      case TaxiRequestStep.sightseeing:
        if (form.dates.length >= TaxiRequestForm.maxSightseeingDates) return TaxiDatesStrings.maxDays;
        return null;
      case TaxiRequestStep.drop:
        if (_canNext(form)) return null;
        return places.drop.isEmpty ? TripStringsTaxiRequest.summaryNoDrop : TripStringsTaxiRequest.summaryChooseDrop;
      case TaxiRequestStep.car:
        return form.blockAt(_c.nowUtc) == TaxiFormBlock.none ? null : form.summaryAt(_c.nowUtc);
    }
  }

  Widget _footer(TaxiRequestForm form, TaxiPickupPlaces places) {
    final last = _step == TaxiRequestStep.car;
    final sending = _c.isBusy(TaxiAction.send) || _c.isBusy(TaxiAction.cancelLegacy);
    final hint = _hint(form, places);
    final enabled = last ? form.blockAt(_c.nowUtc) == TaxiFormBlock.none && !_c.paused.value && !sending : _canNext(form);
    return FlowCta(
      tone: _tone,
      label: last ? TripStringsTaxiRequest.send : OutingStrings.next,
      loading: last && sending,
      onNext: enabled ? (last ? () => unawaited(_send()) : () => _next(form)) : null,
      above: hint == null
          ? null
          : Text(
              hint,
              key: TripTaxiRequestScreen.hintKey,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: Ink3D.text(12.5, FontWeight.w600, Ink3D.sub, height: 1.4, letterSpacing: 0),
            ),
    );
  }
}

/// "Your request" (mock `.sum`): white card radius 22, rows label left and value right.
class TaxiSummaryCard extends StatelessWidget {
  const TaxiSummaryCard({super.key, required this.rows});

  final List<(String, String, String)> rows;

  @override
  Widget build(BuildContext context) => Container(
        key: TripTaxiRequestScreen.summaryKey,
        padding: DS.sym(h: 16, v: 6),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(22), boxShadow: FlowLook.cardIdle()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Container(height: DS.s(1), color: Ink3D.line),
              Semantics(
                container: true,
                label: '${rows[i].$2}: ${rows[i].$3}',
                excludeSemantics: true,
                child: Padding(
                  padding: DS.sym(v: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: DS.s(92),
                        child: Text(rows[i].$2, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                      ),
                      Gap.h(10),
                      Expanded(
                        child: Text(
                          rows[i].$3,
                          key: ValueKey('taxi_sum_${rows[i].$1}'),
                          textAlign: TextAlign.end,
                          style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

class _EmptyPickup extends StatelessWidget {
  const _EmptyPickup({required this.city, required this.tone, required this.onSkip});

  final String city;
  final ListingTone tone;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) => Column(
        key: const ValueKey('taxi_pickup_empty'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoNote(text: '${OutingStrings.noPickupTitle}. ${TripStringsTaxiRequest.pickupNotAvailableFor(city)}', tone: tone),
          Gap.v(12),
          Center(
            child: Tap3D(
              key: const ValueKey('taxi_pickup_skip'),
              onTap: onSkip,
              label: TripStringsTaxiRequest.pickupNo,
              child: Padding(
                padding: DS.sym(v: 10, h: 12),
                child: Text(TripStringsTaxiRequest.pickupNo, style: Ink3D.text(14, FontWeight.w700, tone.text, letterSpacing: 0)),
              ),
            ),
          ),
        ],
      );
}
