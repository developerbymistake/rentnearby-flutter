import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/trip_plan_look.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../../utils/contact_launcher.dart';
import '../controllers/trip_taxi_request_controller.dart';
import '../models/taxi_request_models.dart';
import '../trip_strings_taxi_status.dart';
import '../utils/taxi_result.dart';
import '../widgets/taxi_status/taxi_cancel_sheet.dart';
import '../widgets/taxi_status/taxi_driver_card.dart';
import '../widgets/taxi_status/taxi_rating_card.dart';
import '../widgets/taxi_status/taxi_status_panel.dart';
import '../widgets/taxi_status/taxi_status_states.dart';
import '../widgets/taxi_status/taxi_status_steps.dart';

typedef TaxiOpenRequest = void Function({required bool keepChoices});

class TripTaxiRequestStatusScreen extends StatefulWidget {
  const TripTaxiRequestStatusScreen({
    super.key,
    required this.requestId,
    this.controller,
    this.onDone,
    this.onOpenRequest,
    this.onCall,
    this.onBack,
  });

  final String requestId;
  final TripTaxiRequestController? controller;
  final VoidCallback? onDone;
  final TaxiOpenRequest? onOpenRequest;
  final Future<void> Function(String phone)? onCall;
  final VoidCallback? onBack;

  @override
  State<TripTaxiRequestStatusScreen> createState() => _TripTaxiRequestStatusScreenState();
}

class _TripTaxiRequestStatusScreenState extends State<TripTaxiRequestStatusScreen> {
  static const Set<TaxiAction> _actions = {
    TaxiAction.cancel,
    TaxiAction.changePickup,
    TaxiAction.askMore,
    TaxiAction.select,
    TaxiAction.notAgreed,
    TaxiAction.endTrip,
    TaxiAction.rate,
  };

  late final TripTaxiRequestController _c = widget.controller ?? TripTaxiRequestController.to;
  final Set<String> _called = {};
  int _stars = 0;
  ({int version, String message})? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.attach(widget.requestId);
    });
  }

  @override
  void dispose() {
    _c.detach();
    super.dispose();
  }

  void _done() => (widget.onDone ?? () => Get.back())();

  void _openRequest(bool keepChoices) {
    final open = widget.onOpenRequest;
    if (open != null) {
      open(keepChoices: keepChoices);
    } else {
      Get.back();
    }
  }

  void _call(TaxiDriverCard d) {
    final phone = d.phone;
    if (phone == null) return;
    setState(() => _called.add(d.offerId));
    (widget.onCall ?? ContactLauncher.call)(phone);
  }

  static String _messageOf(TaxiResult<TaxiRequest> r) {
    final server = switch (r) {
      TaxiStateInvalid(:final message) ||
      TaxiAllDriversBusy(:final message) ||
      TaxiNoReadyDriver(:final message) ||
      TaxiNotFound(:final message) ||
      TaxiRefused(:final message) ||
      TaxiPlanLocked(:final message) ||
      TaxiPaused(:final message) =>
        message,
      _ => null,
    };
    if (r is TaxiRefused<TaxiRequest> && r.rateLimited) {
      return r.waitSeconds == null ? TripStringsTaxiStatus.tooFast : ErrorMessages.limitLine(r.waitSeconds);
    }
    if (server != null && server.trim().isNotEmpty) return server.trim();
    return r is TaxiOffline ? TripStringsTaxiStatus.actionOffline : TripStringsTaxiStatus.actionFailed;
  }

  Future<TaxiResult<TaxiRequest>> _act(Future<TaxiResult<TaxiRequest>> Function() action) async {
    final version = _c.request.value?.version ?? -1;
    if (_error != null) setState(() => _error = null);
    final r = await action();
    if (!mounted) return r;
    setState(() => _error = r is TaxiOk<TaxiRequest> ? null : (version: version, message: _messageOf(r)));
    return r;
  }

  Future<void> _cancel(TaxiRequest r) async {
    final choice = await TaxiCancelSheet.show(context, withBooking: r.activeBooking != null);
    if (choice == null || !mounted) return;
    await _act(() => _c.cancel(chip: choice.chip));
  }

  Future<void> _changePickup() async {
    final r = await _act(_c.changePickup);
    if (r is TaxiOk<TaxiRequest> && mounted) _openRequest(false);
  }

  bool get _anyBusy => _actions.any(_c.isBusy);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      body: Obx(() {
        final cur = _c.request.value;
        final r = cur != null && cur.id == widget.requestId ? cur : null;
        final body = r == null ? _loading() : _content(r);
        return TaxiStatusScaffold(
          tone: body.tone,
          art: body.art,
          header: r != null && r.tripName.isNotEmpty ? r.tripName : TripStringsTaxiStatus.title,
          content: body.content,
          buttons: body.bar,
          onBack: widget.onBack ?? () => Get.back(),
        );
      }),
    );
  }

  _Body _loading() {
    if (_c.hasFailed(TaxiAction.load) && !_c.isBusy(TaxiAction.load)) {
      return _Body(TaxiHeroTone.grey, ListingArt.warning, const [
        TaxiPanelHeading(title: TripStringsTaxiStatus.loadFailed),
      ], [
        GradientPillButton(
          key: const ValueKey('status_retry'),
          tone: ListingTone.indigo,
          label: TripStringsTaxiStatus.tryAgain,
          onTap: _c.refreshRequest,
        ),
        _doneOutline(),
      ]);
    }
    return _Body(TaxiHeroTone.blue, ListingArt.taxi, [
      const TaxiPanelHeading(title: TripStringsTaxiStatus.loading),
      Gap.v(16),
      const Center(child: CircularProgressIndicator(color: DesignColors.primary)),
    ], [_doneButton()]);
  }

  Widget _doneButton() => GradientPillButton(
        key: const ValueKey('status_done'),
        tone: ListingTone.indigo,
        label: TripStringsTaxiStatus.done,
        shadows: TripLook.pillShadow,
        onTap: _done,
      );

  Widget _doneOutline() => TaxiOutlineButton(key: const ValueKey('status_done'), label: TripStringsTaxiStatus.done, onTap: _done);

  Widget _askMoreOutline() => TaxiOutlineButton(
        key: const ValueKey('status_ask_more'),
        label: TripStringsTaxiStatus.askMore,
        onTap: _anyBusy ? null : () => _act(_c.askMore),
      );

  Widget _askMoreMain() => GradientPillButton(
        key: const ValueKey('status_ask_more'),
        tone: ListingTone.indigo,
        label: TripStringsTaxiStatus.askMore,
        shadows: TripLook.pillShadow,
        onTap: _anyBusy ? null : () => _act(_c.askMore),
      );

  Widget _pair(Widget a, Widget b) => Row(children: [Expanded(child: a), Gap.h(8), Expanded(child: b)]);

  List<Widget> _cancelRow(TaxiRequest r) => [
        if (r.canCancel && r.activeBooking == null)
          TaxiSoftDangerButton(
            key: const ValueKey('cancel_request'),
            label: TripStringsTaxiStatus.cancelRequest,
            onTap: _anyBusy ? null : () => _cancel(r),
          ),
      ];

  Widget _routeBox(TaxiRequest r) {
    final parts = TripStringsTaxiStatus.requestLine(r).split(' · ').where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return const SizedBox.shrink();
    return Padding(padding: EdgeInsets.only(top: DS.gv(14)), child: TaxiRouteBox(parts: parts));
  }

  Widget _routeLine(TaxiRequest r) => Padding(
        padding: EdgeInsets.only(top: DS.gv(12)),
        child: Text(
          TripStringsTaxiStatus.requestLine(r),
          textAlign: TextAlign.center,
          style: Ink3D.text(12, FontWeight.w400, TripLook.mutedText, height: 1.5, letterSpacing: 0),
        ),
      );

  Widget _steps(TaxiStepStage stage) => Padding(padding: EdgeInsets.only(top: DS.gv(14)), child: TaxiStatusSteps(stage: stage));

  Widget _failedLine(TaxiRequest r) {
    final e = _error;
    if (e == null || e.version != r.version) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: DS.gv(12)),
      child: Text(
        e.message,
        key: const ValueKey('status_failed_line'),
        textAlign: TextAlign.center,
        style: Ink3D.text(13, FontWeight.w600, Form3D.errorText),
      ),
    );
  }

  Widget _lapseLine(TaxiRequest r) {
    final l = _c.lapse.value;
    if (l == null || l.requestId != r.id) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: DS.gv(14)),
      child: Text(
        l.unavailable ? TripStringsTaxiStatus.driverUnavailable : TripStringsTaxiStatus.driverDidNotConfirm,
        key: const ValueKey('status_lapse_line'),
        textAlign: TextAlign.center,
        style: Ink3D.text(14, FontWeight.w700, Form3D.errorText),
      ),
    );
  }

  _Body _content(TaxiRequest r) {
    switch (r.view) {
      case RequestView.finding:
        return _finding(r, TripStringsTaxiStatus.asked(r.askedCount, r.pickup?.name ?? ''));
      case RequestView.findingWaiting:
        return _finding(r, TripStringsTaxiStatus.waitingSub);
      case RequestView.noReply:
        return _finding(r, TripStringsTaxiStatus.waitingSub, noReply: true);
      case RequestView.collecting:
      case RequestView.selected:
        return _choosing(r);
      case RequestView.booked:
      case RequestView.inProgress:
        return _booked(r);
      case RequestView.rate:
        return _rate(r);
      case RequestView.done:
        return _thanks(r);
      case RequestView.busy:
        return _busy(r, noReady: r.endReason == RequestEndReason.noReadyDriver);
      case RequestView.ended:
        final b = r.booking;
        if (b != null && b.canRate) return _rate(r);
        if (b != null && b.leftDuringTrip && r.rating != null) return _thanks(r);
        if (r.endReason == RequestEndReason.noReadyDriver) return _busy(r, noReady: true);
        return _ended(r);
      case RequestView.unknown:
        return _neutral();
    }
  }

  _Body _finding(TaxiRequest r, String sub, {bool noReply = false}) {
    final stalled = r.canAskMore && !r.stillAsking;
    return _Body(noReply ? TaxiHeroTone.orange : TaxiHeroTone.blue, ListingArt.taxi, [
      TaxiPanelHeading(
        title: noReply ? TripStringsTaxiStatus.noReplySub : TripStringsTaxiStatus.stepFinding,
        sub: stalled ? TripStringsTaxiStatus.noDriverAgreed : sub,
      ),
      _steps(TaxiStepStage.finding),
      _lapseLine(r),
      _routeBox(r),
      _failedLine(r),
    ], [
      if (r.canAskMore) _askMoreMain(),
      if (noReply)
        _pair(
          TaxiOutlineButton(
            key: const ValueKey('status_change_pickup'),
            label: TripStringsTaxiStatus.changePickup,
            onTap: _anyBusy ? null : _changePickup,
          ),
          _doneOutline(),
        )
      else if (r.canAskMore)
        _doneOutline()
      else
        _doneButton(),
      ..._cancelRow(r),
    ]);
  }

  _Body _choosing(TaxiRequest r) {
    final chosen = r.selectedDriver;
    final shown = [
      for (final d in r.drivers)
        if (d.state == OfferState.accepted || d.state == OfferState.selected || d.state == OfferState.confirmed) d,
    ]..sort((a, b) => (b.state == OfferState.selected ? 1 : 0).compareTo(a.state == OfferState.selected ? 1 : 0));
    return _Body(chosen == null ? TaxiHeroTone.blue : TaxiHeroTone.orange, ListingArt.taxi, [
      TaxiPanelHeading(
        title: chosen == null ? TripStringsTaxiStatus.stepChoose : TripStringsTaxiStatus.waitingFor(chosen.name),
        titleKey: chosen == null ? null : const ValueKey('status_waiting_for'),
        sub: chosen == null ? TripStringsTaxiStatus.stepChooseSub : TripStringsTaxiStatus.stepBookedSub,
      ),
      _steps(TaxiStepStage.choosing),
      if (chosen == null) _lapseLine(r),
      for (final d in shown) ...[
        Gap.v(12),
        TaxiDriverCardView(
          driver: d,
          mode: d.state == OfferState.selected || d.state == OfferState.confirmed
              ? TaxiDriverMode.selected
              : (chosen != null ? TaxiDriverMode.onHold : TaxiDriverMode.choose),
          showSelect: d.canSelect && chosen == null,
          calling: _called.contains(d.offerId),
          enabled: !_anyBusy,
          onCall: d.phone == null ? null : () => _call(d),
          onSelect: () => _act(() => _c.select(d.offerId)),
          onNotAgreed: () => _act(() => _c.notAgreed(d.offerId)),
        ),
      ],
      if (r.stillAsking)
        Padding(
          key: const ValueKey('status_still_asking'),
          padding: EdgeInsets.only(top: DS.gv(12)),
          child: Text(
            TripStringsTaxiStatus.stillAsking,
            textAlign: TextAlign.center,
            style: Ink3D.text(12.5, FontWeight.w400, TripLook.mutedText, letterSpacing: 0),
          ),
        ),
      _routeLine(r),
      _failedLine(r),
    ], [
      if (r.canAskMore) _pair(_askMoreOutline(), _doneOutline()) else _doneButton(),
      ..._cancelRow(r),
    ]);
  }

  _Body _booked(TaxiRequest r) {
    final d = r.selectedDriver;
    final progress = r.view == RequestView.inProgress;
    final day = r.booking?.dayNumber;
    return _Body(TaxiHeroTone.green, ListingArt.taxi, [
      TaxiPanelHeading(
        title: progress ? TripStringsTaxiStatus.inProgress : TripStringsTaxiStatus.booked,
        sub: progress ? (day == null ? null : TripStringsTaxiStatus.dayOf(day, r.dayCount)) : TripStringsTaxiStatus.stepBookedSub,
      ),
      if (!progress) _steps(TaxiStepStage.booked),
      Gap.v(14),
      TaxiBookedCard(
        request: r,
        driver: d,
        enabled: !_anyBusy,
        onCall: d?.phone == null ? null : () => _call(d!),
        onCancel: () => _cancel(r),
        onEnd: () => _act(_c.endTrip),
      ),
      _routeLine(r),
      _failedLine(r),
    ], [_doneButton()]);
  }

  _Body _rate(TaxiRequest r) {
    final d = r.selectedDriver;
    return _Body(TaxiHeroTone.blue, ListingArt.panda, [
      const TaxiPanelHeading(title: TripStringsTaxiStatus.rateTitle),
      if (d != null) ...[
        Gap.v(6),
        Text(d.name, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
        Text(
          TripStringsTaxiStatus.vehicleLine(d.vehicle, d.seats),
          textAlign: TextAlign.center,
          style: Ink3D.text(12.5, FontWeight.w400, TripLook.mutedText, letterSpacing: 0),
        ),
      ],
      Gap.v(18),
      TaxiRatingCard(stars: _stars, onStar: (s) => setState(() => _stars = s)),
      _failedLine(r),
    ], [
      GradientPillButton(
        key: const ValueKey('rate_submit'),
        tone: ListingTone.indigo,
        label: TripStringsTaxiStatus.submit,
        shadows: TripLook.pillShadow,
        offColor: TripLook.disabledFill,
        enabled: _stars > 0 && !_anyBusy,
        onTap: () => _act(() => _c.rate(_stars)),
      ),
    ]);
  }

  _Body _thanks(TaxiRequest r) => _Body(TaxiHeroTone.green, ListingArt.star, [
        TaxiPanelHeading(title: TripStringsTaxiStatus.thankYou, sub: r.selectedDriver?.name),
        Gap.v(14),
        Center(child: TaxiStars(filled: r.rating?.stars ?? 0, size: 40, gap: 8)),
      ], [_doneButton()]);

  _Body _busy(TaxiRequest r, {bool noReady = false}) => _Body(TaxiHeroTone.orange, ListingArt.alarmClock, [
        KeyedSubtree(
          key: ValueKey(noReady ? 'status_no_ready' : 'status_busy'),
          child: TaxiPanelHeading(
            title: noReady ? TripStringsTaxiStatus.noReadyTitle : TripStringsTaxiStatus.busyTitle,
            sub: noReady ? TripStringsTaxiStatus.noReadySub : TripStringsTaxiStatus.busySub,
          ),
        ),
        _routeBox(r),
      ], [
        GradientPillButton(
          key: const ValueKey('busy_try_again'),
          tone: ListingTone.indigo,
          label: TripStringsTaxiStatus.tryAgain,
          shadows: TripLook.pillShadow,
          onTap: () => _openRequest(true),
        ),
        TaxiOutlineButton(
          key: const ValueKey('busy_change_pickup'),
          label: TripStringsTaxiStatus.changePickup,
          onTap: () => _openRequest(false),
        ),
      ]);

  _Body _ended(TaxiRequest r) => _Body(TaxiHeroTone.grey, ListingArt.taxi, [
        const TaxiPanelHeading(title: TripStringsTaxiStatus.endedTitle, sub: TripStringsTaxiStatus.endedSub),
        _routeBox(r),
      ], [
        GradientPillButton(
          key: const ValueKey('ended_request_again'),
          tone: ListingTone.indigo,
          label: TripStringsTaxiStatus.requestAgain,
          shadows: TripLook.pillShadow,
          onTap: () => _openRequest(false),
        ),
        _doneOutline(),
      ]);

  _Body _neutral() => _Body(TaxiHeroTone.blue, ListingArt.taxi, const [
        KeyedSubtree(
          key: ValueKey('status_neutral_card'),
          child: TaxiPanelHeading(title: TripStringsTaxiStatus.neutralTitle, sub: TripStringsTaxiStatus.neutralSub),
        ),
      ], [_doneButton()]);
}

class _Body {
  const _Body(this.tone, this.art, this.content, this.bar);

  final TaxiHeroTone tone;
  final String art;
  final List<Widget> content;
  final List<Widget> bar;
}
