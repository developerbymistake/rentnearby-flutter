import 'dart:async';

import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/trip_customize_look.dart';
import 'package:bakhli/design/extra/trip_plan_look.dart';
import 'package:bakhli/utils/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/trip_taxi_request_controller.dart';
import '../models/taxi_request_models.dart';
import '../trip_strings_taxi_request.dart';
import '../utils/taxi_request_form.dart';
import '../utils/taxi_result.dart';
import '../utils/taxi_request_errors.dart';
import '../widgets/taxi_request/taxi_day_rows.dart';
import '../widgets/taxi_request/taxi_option_row.dart';
import '../widgets/taxi_request/taxi_request_look.dart';
import '../widgets/taxi_request/taxi_segmented.dart';
import '../widgets/taxi_request/taxi_step_dots.dart';
import '../widgets/trip_plan_header.dart';

enum TaxiRequestStep { pickup, sightseeing, drop, car }

class TripTaxiRequestScreen extends StatefulWidget {
  const TripTaxiRequestScreen({
    super.key,
    required this.controller,
    required this.tripId,
    required this.rows,
    required this.onSent,
    this.dayStats = const [],
    this.onTryAnotherCity,
    this.onBack,
  });

  final TripTaxiRequestController controller;
  final String tripId;
  final List<TaxiRequestDayRow> rows;
  final List<TaxiDayStat> dayStats;
  final void Function(TaxiRequest request) onSent;
  final VoidCallback? onTryAnotherCity;
  final VoidCallback? onBack;

  static const double _maxWidth = 640;
  static const double _buttonFont = 14;

  @override
  State<TripTaxiRequestScreen> createState() => _TripTaxiRequestScreenState();
}

class _TripTaxiRequestScreenState extends State<TripTaxiRequestScreen> {
  TaxiRequestStep _step = TaxiRequestStep.pickup;
  bool _dropOther = false;

  TripTaxiRequestController get _c => widget.controller;

  static const int _count = 4;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _c.loadPlaces(
      widget.tripId,
      planDays: [for (final r in widget.rows) r.day],
      dayStats: widget.dayStats,
      pastDays: TaxiDayRows.pastOf(widget.rows),
    );
  }

  void _edit(TaxiRequestForm Function(TaxiRequestForm f) change) => _c.editForm(change);

  void _goTo(TaxiRequestStep step) {
    if (step != _step) setState(() => _step = step);
  }

  void _back() {
    if (_step.index > 0) {
      _goTo(TaxiRequestStep.values[_step.index - 1]);
    } else {
      (widget.onBack ?? () => Get.back())();
    }
  }

  void _next() {
    if (_step.index < _count - 1) _goTo(TaxiRequestStep.values[_step.index + 1]);
  }

  Future<void> _send() => _handle(_c.send());

  Future<void> _handle(Future<TaxiResult<TaxiRequest>> pending) async {
    final r = await pending;
    if (!mounted) return;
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
        await _load();
        if (!mounted) return;
        setState(() {
          _dropOther = false;
          _step = pickup ? TaxiRequestStep.pickup : TaxiRequestStep.drop;
        });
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
        await _load();
      case TaxiRefused<TaxiRequest>(:final type) when TaxiRequestErrors.isDayInPast(type):
        AppToast.error(TaxiRequestErrors.dayInPastMessage(type));
        await _load();
      case TaxiRefused<TaxiRequest>(:final message):
        AppToast.error(message ?? TripStringsTaxiRequest.sendFailed);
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
        tone: ListingTone.indigo,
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
    await _handle(_c.cancelLegacyTaxi());
  }

  String _stepName(TaxiRequestStep s) => switch (s) {
        TaxiRequestStep.pickup => TripStringsTaxiRequest.pickupStep,
        TaxiRequestStep.sightseeing => TripStringsTaxiRequest.sightseeingStep,
        TaxiRequestStep.drop => TripStringsTaxiRequest.dropStep,
        TaxiRequestStep.car => TripStringsTaxiRequest.carTitle,
      };

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    final name = _stepName(_step);
    return PopScope(
      canPop: _step == TaxiRequestStep.pickup,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: DesignColors.scaffold,
        body: Column(
          children: [
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: TripFlowHeader(
                title: TripStringsTaxiRequest.title,
                subtitle: TripStringsTaxiRequest.stepOf(_step.index + 1, _count, name),
                onBack: _back,
                trailing: [_menu()],
                bottom: TaxiStepDots(step: _step.index, count: _count, name: name),
              ),
            ),
            Expanded(
              child: Obx(() {
                final form = _c.form.value;
                final places = _c.places.value;
                if (form == null || places == null) return _loading(tone);
                return Column(
                  children: [
                    Expanded(child: _body(form, places)),
                    _bottom(form, places, tone),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menu() => PopupMenuButton<int>(
        key: const ValueKey('taxi_request_menu'),
        tooltip: TripStringsTaxiRequest.moreOptions,
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: DS.circular(12)),
        color: DesignColors.surface,
        onSelected: (_) => (widget.onTryAnotherCity ?? () => Get.back())(),
        itemBuilder: (_) => [
          PopupMenuItem<int>(
            value: 0,
            child: Text(TripStringsTaxiRequest.tryAnotherCity, style: Ink3D.text(13, FontWeight.w600, Ink3D.title)),
          ),
        ],
        child: TripMenuDots.box(),
      );

  Widget _loading(ListingTone tone) {
    if (_c.isBusy(TaxiAction.places)) {
      return Center(child: CircularProgressIndicator(color: tone.g2));
    }
    return Center(
      child: Padding(
        padding: DS.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(TripStringsTaxiRequest.loadFailed, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w600, Ink3D.sub)),
            Gap.v(14),
            WhitePillButton(
              key: const ValueKey('taxi_request_retry'),
              tone: tone,
              label: TripStringsTaxiRequest.retry,
              onTap: () => unawaited(_load()),
              expand: false,
              height: 44,
              fontSize: TripTaxiRequestScreen._buttonFont,
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(TaxiRequestForm form, TaxiPickupPlaces places) {
    final tone = ListingTone.indigo;
    final content = switch (_step) {
      TaxiRequestStep.pickup => _pickupStep(form, places),
      TaxiRequestStep.sightseeing => _sightseeingStep(form),
      TaxiRequestStep.drop => _dropStep(form, places),
      TaxiRequestStep.car => _carStep(form, places),
    };
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: TripTaxiRequestScreen._maxWidth),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, if (current != null) current]),
          child: SingleChildScrollView(
            key: ValueKey('taxi_step_${_step.name}'),
            padding: EdgeInsets.fromLTRB(DS.s(18), DS.gv(16), DS.s(18), DS.gv(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_c.paused.value) ...[
                  Container(
                    key: const ValueKey('taxi_request_paused'),
                    padding: DS.sym(h: 14, v: 10),
                    decoration: BoxDecoration(color: tone.tint, borderRadius: DS.circular(14)),
                    child: Text(TripStringsTaxiRequest.paused, style: Ink3D.text(13, FontWeight.w700, tone.text)),
                  ),
                  Gap.v(14),
                ],
                ...content,
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _question(String title, String sub) => [
        Text(title, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
        Gap.v(4),
        Text(sub, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
        Gap.v(14),
      ];

  Widget _label(String text) => Padding(
        padding: DS.insets(l: 4, t: 18, r: 4, b: 10),
        child: Text(text.toUpperCase(), style: Ink3D.text(12.5, FontWeight.w700, TripLook.mutedText, letterSpacing: 0)),
      );

  Widget _yesNo({required String prefix, required String yes, required String no, required bool on, required bool yesEnabled, required ValueChanged<bool> onChanged}) {
    return TaxiSegmented(
      key: ValueKey('${prefix}_switch'),
      labels: [yes, no],
      keys: [ValueKey('${prefix}_yes'), ValueKey('${prefix}_no')],
      selected: on ? 0 : 1,
      enabled: (i) => i == 1 || yesEnabled,
      onChanged: (i) => onChanged(i == 0),
    );
  }

  List<Widget> _pickupStep(TaxiRequestForm form, TaxiPickupPlaces places) => [
        ..._question(TripStringsTaxiRequest.pickupQuestion, form.pickupPast ? TripStringsTaxiRequest.pickupPassed : TripStringsTaxiRequest.pickupSub),
        _yesNo(
          prefix: 'taxi_pickup',
          yes: TripStringsTaxiRequest.pickupYes,
          no: TripStringsTaxiRequest.pickupNo,
          on: form.pickupOn,
          yesEnabled: !form.pickupPast,
          onChanged: (v) => _edit((f) => f.setPickupOn(v)),
        ),
        if (form.pickupOn) ...[
          if (places.pickup.isEmpty) ...[
            Gap.v(20),
            _EmptyPickup(
              city: places.firstCity.name,
              onSkip: () => _edit((f) => f.setPickupOn(false)),
              onTryAnother: widget.onTryAnotherCity ?? () => Get.back(),
            ),
          ] else ...[
            _label(TripStringsTaxiRequest.choosePickupLabel),
            for (final p in places.pickup)
              TaxiOptionRow(
                key: ValueKey('taxi_pickup_${p.cityKey}'),
                title: p.name,
                sub: TripStringsTaxiRequest.pickupDay,
                chip: TripStringsTaxiRequest.drivers(p.drivers),
                selected: form.pickupCityKey == p.cityKey,
                onTap: () => _edit((f) => f.choosePickup(p.cityKey)),
              ),
          ],
        ],
      ];

  List<Widget> _sightseeingStep(TaxiRequestForm form) => [
        ..._question(TripStringsTaxiRequest.sightseeingQuestion, TripStringsTaxiRequest.sightseeingHelp),
        TaxiDayRows(rows: widget.rows, selected: form.days, onToggle: (d) => _edit((f) => f.toggleDay(d))),
      ];

  bool _dropNeedsPick(TaxiRequestForm form) => form.dropOn && (!form.dropIsSameAsPickup || _dropOther);

  List<Widget> _dropStep(TaxiRequestForm form, TaxiPickupPlaces places) {
    final other = _dropNeedsPick(form);
    final chosen = form.dropSame ? null : form.dropCityKey;
    return [
      ..._question(TripStringsTaxiRequest.dropQuestion, form.dropPast ? TripStringsTaxiRequest.dropPassed : TripStringsTaxiRequest.dropSub),
      _yesNo(
        prefix: 'taxi_drop',
        yes: TripStringsTaxiRequest.dropYes,
        no: TripStringsTaxiRequest.dropNo,
        on: form.dropOn,
        yesEnabled: !form.dropPast,
        onChanged: (v) {
          if (!v) setState(() => _dropOther = false);
          _edit((f) => f.setDropOn(v));
        },
      ),
      if (form.dropOn) ...[
        Gap.v(14),
        if (form.pickupOn) ...[
          TaxiOptionRow(
            key: const ValueKey('taxi_drop_same'),
            title: TripStringsTaxiRequest.sameAsPickup,
            sub: form.pickupPlace?.name,
            selected: !other,
            onTap: () {
              setState(() => _dropOther = false);
              _edit((f) => f.dropSameAsPickup());
            },
          ),
          TaxiOptionRow(
            key: const ValueKey('taxi_drop_other'),
            title: TripStringsTaxiRequest.chooseAnother,
            sub: TripStringsTaxiRequest.chooseAnotherSub,
            selected: other,
            onTap: () => setState(() => _dropOther = true),
          ),
        ],
        if (other) ...[
          _label(TripStringsTaxiRequest.chooseDropLabel),
          if (places.drop.isEmpty)
            Padding(
              key: const ValueKey('taxi_drop_empty'),
              padding: DS.sym(h: 16, v: 20),
              child: Text(TripStringsTaxiRequest.noDropTitle, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, Ink3D.sub)),
            )
          else
            for (final p in places.drop)
              TaxiOptionRow(
                key: ValueKey('taxi_drop_${p.cityKey}'),
                title: p.name,
                chip: TripStringsTaxiRequest.drivers(p.drivers),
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

  List<Widget> _carStep(TaxiRequestForm form, TaxiPickupPlaces places) {
    const seats = TaxiSeats.options;
    final at = seats.indexOf(form.seats);
    const notNeeded = TripStringsTaxiRequest.notNeeded;
    return [
      ..._question(TripStringsTaxiRequest.carQuestion, TripStringsTaxiRequest.setFromTravellers(places.travellers)),
      TaxiSegmented(
        key: const ValueKey('taxi_seats'),
        labels: [for (final s in seats) TripStringsTaxiRequest.seatsLabel(s)],
        keys: [for (final s in seats) ValueKey('taxi_seat_$s')],
        selected: at < 0 ? 0 : at,
        enabled: (i) => form.seatEnabled(seats[i]),
        onChanged: (i) => _edit((f) => f.setSeats(seats[i])),
      ),
      _label(TripStringsTaxiRequest.yourRequest),
      _SummaryCard(rows: [
        (
          'pickup',
          TripStringsTaxiRequest.pickupStep,
          form.pickupOn ? (form.pickupPlace?.name ?? TripStringsTaxiRequest.summaryChoosePickup) : notNeeded,
        ),
        ('sightseeing', TripStringsTaxiRequest.sightseeingStep, form.sightseeingActive ? TripStringsTaxiRequest.groupDays(form.sightseeingDays.length) : notNeeded),
        (
          'drop',
          TripStringsTaxiRequest.dropStep,
          !form.dropOn
              ? notNeeded
              : (form.dropIsSameAsPickup ? TripStringsTaxiRequest.sameAsPickup : (form.dropPlace?.name ?? TripStringsTaxiRequest.summaryChooseDrop)),
        ),
        ('car', TripStringsTaxiRequest.rowCar, TripStringsTaxiRequest.seatsLabel(form.seats)),
      ]),
    ];
  }

  bool _canNext(TaxiRequestForm form) => switch (_step) {
        TaxiRequestStep.pickup => !form.pickupOn || form.pickupPlace != null,
        TaxiRequestStep.sightseeing => true,
        TaxiRequestStep.drop => !_dropNeedsPick(form) || (!form.dropSame && form.dropPlace != null),
        TaxiRequestStep.car => false,
      };

  String? _hint(TaxiRequestForm form, TaxiPickupPlaces places) {
    switch (_step) {
      case TaxiRequestStep.pickup:
        if (!form.pickupOn || form.pickupPlace != null) return null;
        return places.pickup.isEmpty ? TripStringsTaxiRequest.summaryNoPickup : TripStringsTaxiRequest.summaryChoosePickup;
      case TaxiRequestStep.sightseeing:
        if (!form.sightseeingActive) return TripStringsTaxiRequest.noSightseeing;
        final days = TripStringsTaxiRequest.summaryDays(form.sightseeingDays.length);
        return days[0].toUpperCase() + days.substring(1);
      case TaxiRequestStep.drop:
        if (_canNext(form)) return null;
        return places.drop.isEmpty ? TripStringsTaxiRequest.summaryNoDrop : TripStringsTaxiRequest.summaryChooseDrop;
      case TaxiRequestStep.car:
        return form.canSend ? null : form.summary;
    }
  }

  Widget _bottom(TaxiRequestForm form, TaxiPickupPlaces places, ListingTone tone) {
    final sending = _c.isBusy(TaxiAction.send) || _c.isBusy(TaxiAction.cancelLegacy);
    final hint = _hint(form, places);
    final last = _step == TaxiRequestStep.car;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.br(TripCustomizeLook.barRadius),
        boxShadow: DS.shadows(Ink3D.topEdge),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(16), DS.s(12), DS.s(16), DS.s(16) + MediaQuery.paddingOf(context).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hint != null) ...[
              Padding(
                padding: DS.sym(h: 4),
                child: Text(
                  hint,
                  key: const ValueKey('taxi_request_summary'),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Ink3D.text(12.5, FontWeight.w600, Ink3D.sub, height: 1.4, letterSpacing: 0),
                ),
              ),
              SizedBox(height: DS.s(10)),
            ],
            Row(
              children: [
                if (_step.index > 0) ...[
                  WhitePillButton(
                    key: const ValueKey('taxi_step_back'),
                    tone: tone,
                    label: TripStringsTaxiRequest.back,
                    onTap: _back,
                    expand: false,
                  ),
                  Gap.h(12),
                ],
                Expanded(
                  child: last
                      ? GradientPillButton(
                          key: const ValueKey('taxi_request_send'),
                          tone: tone,
                          label: TripStringsTaxiRequest.send,
                          shadows: TripLook.pillShadow,
                          offColor: TripLook.disabledFill,
                          enabled: form.canSend && !_c.paused.value,
                          loading: sending,
                          onTap: () => unawaited(_send()),
                        )
                      : GradientPillButton(
                          key: const ValueKey('taxi_step_next'),
                          tone: tone,
                          label: TripStringsTaxiRequest.next,
                          shadows: TripLook.pillShadow,
                          offColor: TripLook.disabledFill,
                          enabled: _canNext(form),
                          onTap: _next,
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.rows});

  final List<(String, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('taxi_request_card'),
      padding: DS.sym(h: 16, v: 4),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.br(TripCustomizeLook.errorRadius),
        boxShadow: DS.shadows(TaxiRequestLook.dayRow),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Container(height: DS.s(1), color: Ink3D.line),
            Padding(
              padding: DS.sym(v: 11),
              child: Row(
                children: [
                  Text(rows[i].$2, style: Ink3D.text(13, FontWeight.w400, TripLook.mutedText, letterSpacing: 0)),
                  Gap.h(10),
                  Expanded(
                    child: Text(
                      rows[i].$3,
                      key: ValueKey('taxi_sum_${rows[i].$1}'),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Ink3D.text(13, FontWeight.w600, Ink3D.title, letterSpacing: 0),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyPickup extends StatelessWidget {
  const _EmptyPickup({required this.city, required this.onSkip, required this.onTryAnother});

  final String city;
  final VoidCallback onSkip;
  final VoidCallback onTryAnother;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('taxi_pickup_empty'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(TravelIcon.warning, width: DS.s(56), height: DS.s(56), fit: BoxFit.contain),
        Gap.v(8),
        Text(TripStringsTaxiRequest.noDriversTitle, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
        Gap.v(4),
        Text(
          TripStringsTaxiRequest.pickupNotAvailableFor(city),
          textAlign: TextAlign.center,
          style: Ink3D.text(12.5, FontWeight.w400, TripLook.mutedText, letterSpacing: 0),
        ),
        Gap.v(14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: DS.gh(12),
          runSpacing: DS.gv(12),
          children: [
            _pill(const ValueKey('taxi_pickup_skip'), TripStringsTaxiRequest.skipTaxi, onSkip),
            _pill(const ValueKey('taxi_pickup_try_another'), TripStringsTaxiRequest.tryAnotherCity, onTryAnother),
          ],
        ),
      ],
    );
  }

  Widget _pill(Key key, String label, VoidCallback onTap) {
    return Tap3D(
      key: key,
      onTap: onTap,
      label: label,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(40)),
        padding: DS.sym(h: 18),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(20), boxShadow: DS.shadows(TaxiRequestLook.whitePill)),
        child: Center(widthFactor: 1, child: Text(label, maxLines: 1, style: Ink3D.text(12.5, FontWeight.w700, ListingTone.indigo.text, letterSpacing: 0))),
      ),
    );
  }
}
