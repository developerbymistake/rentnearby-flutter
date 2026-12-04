import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../outings/controllers/outing_create_controller.dart';
import '../outings/outing_look.dart';
import '../outings/outing_strings.dart';
import 'event_location_gate.dart';

/// Frames E1, E1b, E1c: the event location gate (no step bar, its row kept). After Open settings the gate re-checks on resume.
class EventLocationStep extends StatefulWidget {
  const EventLocationStep({super.key, required this.c, required this.onMakePlan});

  final OutingCreateController c;
  final VoidCallback onMakePlan;

  static const Key infoKey = ValueKey('gate_info');
  static const Key readingKey = ValueKey('gate_reading');

  @override
  State<EventLocationStep> createState() => _EventLocationStepState();
}

class _EventLocationStepState extends State<EventLocationStep> with WidgetsBindingObserver {
  OutingCreateController get c => widget.c;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = c.gateState.value;
    if (state == AppLifecycleState.resumed && (s == EventGateState.denied || s == EventGateState.serviceOff)) c.runGate(ask: false);
  }

  void _close() => Navigator.of(context).maybePop();

  // Location already allowed, the fix is being read: the E2 question with the loading rows, no permission copy.
  Widget _reading(ListingTone tone) => CreateFlowScaffold(
        key: const ValueKey('gate_checking'),
        tone: tone,
        keepStepRoom: true,
        title: OutingStrings.createHeader(c.kind),
        largeHeader: true,
        question: QuestionBlock(title: OutingStrings.eventWhereTitle, sub: OutingStrings.findingCitySub, art: ListingArt.roundPushpin, tone: tone),
        body: FlowBody(children: [
          Container(
            key: EventLocationStep.readingKey,
            decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(FlowLook.rowRadius), boxShadow: FlowLook.cardIdle()),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [for (var i = 0; i < 3; i++) const SkeletonListRow()]),
          ),
        ]),
        footer: FlowCta(label: OutingStrings.next, tone: tone, loading: true, onNext: null),
      );

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.event;
    final s = c.gateState.value;
    final off = s == EventGateState.denied || s == EventGateState.serviceOff;
    final retry = s == EventGateState.noFix || s == EventGateState.tryAgain;
    final notOpen = s == EventGateState.notOpen;
    if (s == EventGateState.checking && !c.gateAsking) return _reading(tone);
    final String title, sub, info, cta;
    final VoidCallback? action;
    String? second;
    VoidCallback? onSecond;
    if (notOpen) {
      title = OutingStrings.notOpenAreaTitle;
      sub = OutingStrings.notOpenAreaSub;
      info = OutingStrings.notOpenAreaInfo;
      cta = OutingStrings.makeAPlan;
      action = widget.onMakePlan;
      second = OutingStrings.back;
      onSecond = _close;
    } else if (off) {
      title = OutingStrings.locationOffTitle;
      sub = OutingStrings.locationOffSub;
      info = OutingStrings.locationOffInfo;
      cta = OutingStrings.openSettings;
      action = () => s == EventGateState.serviceOff ? c.gate.device.openLocationSettings() : c.gate.device.openAppSettings();
      second = OutingStrings.notNow;
      onSecond = _close;
    } else if (retry) {
      // Permission is already granted here: a retry never asks again, so its check shows the reading rows.
      title = OutingStrings.eventWhereTitle;
      sub = OutingStrings.cityNotFoundSub;
      info = s == EventGateState.noFix ? OutingStrings.noFixInfo : OutingStrings.waitMoment;
      cta = OutingStrings.tryAgain;
      action = () => c.runGate(ask: false);
      second = OutingStrings.notNow;
      onSecond = _close;
    } else {
      title = OutingStrings.allowLocationTitle;
      sub = OutingStrings.allowLocationSub;
      info = OutingStrings.allowLocationInfo;
      cta = OutingStrings.allowLocation;
      action = () => c.runGate(ask: true);
    }
    return CreateFlowScaffold(
      key: ValueKey('gate_${s.name}'),
      tone: tone,
      keepStepRoom: true,
      title: OutingStrings.createHeader(c.kind),
      largeHeader: true,
      question: QuestionBlock(title: title, sub: sub, art: notOpen ? ListingArt.compass : ListingArt.roundPushpin, tone: tone),
      body: FlowBody(children: [InfoNote(key: EventLocationStep.infoKey, text: info, tone: tone)]),
      footer: FlowCta(
        label: cta,
        tone: tone,
        loading: s == EventGateState.checking,
        onNext: s == EventGateState.checking ? null : action,
        secondaryLabel: second,
        onSecondary: onSecond,
      ),
    );
  }
}
