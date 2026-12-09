import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../events/event_date_time_step.dart';
import '../../events/event_city_step.dart';
import '../../events/event_location_gate.dart';
import '../../events/event_location_step.dart';
import '../../face/face_gate.dart';
import '../../face/face_gate_strings.dart';
import '../../rides/create/ride_meet_step.dart';
import '../../rides/ride_strings.dart';
import '../../trip/widgets/hub/hub_art.dart';
import '../controllers/outing_create_controller.dart';
import '../data/outing_errors.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_route_names.dart';
import '../outing_strings.dart';
import 'create_limits.dart';
import 'outing_created_dialog.dart';
import 'similar/similar_outings_check.dart';
import 'similar/similar_outings_sheet.dart';
import 'steps/about_step.dart';
import 'steps/city_step.dart';
import 'steps/name_step.dart';
import 'steps/size_step.dart';
import 'steps/visibility_step.dart';
import 'steps/when_step.dart';
import 'steps/who_step.dart';
import '../../../services/notification_service.dart';

/// The create flow of plans, events and rides (frames 1-9, E1-E9, ride meet_b, 1-9): the moved post wizard shell on the create kit.
class OutingCreateScreen extends StatefulWidget {
  const OutingCreateScreen({super.key, required this.kind, this.controller});

  final OutingKind kind;
  final OutingCreateController? controller;

  static OutingCreateScreen fromRoute() => OutingCreateScreen(kind: ItemKind.parse(OutingNav.args()[OutingRouteArgs.kind]));

  static String artOf(OutingStepId id, OutingKind kind) => switch (id) {
        OutingStepId.meet => ListingArt.roundPushpin,
        OutingStepId.city => ListingArt.compass,
        OutingStepId.place => ListingArt.roundPushpin,
        // Ride frame 2 draws the plan suitcase.
        OutingStepId.name => kind == OutingKind.ride ? ListingArt.luggage : OutingLook.art(kind),
        OutingStepId.when => ListingArt.calendar,
        OutingStepId.dateTime => ListingArt.alarmClock,
        OutingStepId.size => HubArt.buddies,
        OutingStepId.who => ListingArt.shield,
        OutingStepId.visibility => ListingArt.locked,
        OutingStepId.about => ListingArt.memo,
      };

  @override
  State<OutingCreateScreen> createState() => _OutingCreateScreenState();
}

class _OutingCreateScreenState extends State<OutingCreateScreen> {
  late final String _tag = 'create:${widget.kind.wire}:${identityHashCode(this)}';
  late final OutingCreateController c = Get.put(widget.controller ?? OutingCreateController(kind: widget.kind), tag: _tag);
  late final SimilarOutingsCheck _similar = SimilarOutingsCheck(repository: c.repository);
  final List<Worker> _workers = [];
  int _precachedFor = -1;

  OutingKind get kind => widget.kind;
  ListingTone get tone => OutingLook.tone(kind);

  @override
  void initState() {
    super.initState();
    void rebuild(_) {
      if (mounted) setState(() {});
    }

    _workers
      ..add(ever<int>(c.step, rebuild))
      ..add(ever<bool>(c.ready, rebuild))
      ..add(ever<EventGateState>(c.gateState, rebuild));
  }

  @override
  void dispose() {
    for (final w in _workers) {
      w.dispose();
    }
    _similar.cancel();
    Get.delete<OutingCreateController>(tag: _tag);
    super.dispose();
  }

  void _back() {
    if (!c.back()) Navigator.of(context).maybePop();
  }

  void _precacheNext() {
    final i = c.step.value;
    if (_precachedFor == i) return;
    _precachedFor = i;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (var k = i + 1; k <= i + 2 && k < c.steps.length; k++) {
        precacheImage(AssetImage(OutingCreateScreen.artOf(c.steps[k], kind)), context).ignore();
      }
    });
  }

  Future<void> _create() async {
    await FlowKeyboard.closeAndSettle(context);
    if (!mounted) return;
    final r = await c.submit();
    if (!mounted) return;
    switch (r) {
      case OutingCreated(:final page):
        FaceGate.noteAccepted();
        await _created(page.tripId);
      case OutingCreateRefused(:final failure, :final wanted):
        await _refused(failure, wanted);
      case OutingCreateBusy():
        break;
    }
  }

  Future<void> _created(String tripId) async {
    await FlowKeyboard.closeAndSettle(context);
    if (!mounted) return;
    final invite = await OutingCreatedDialog.show(context, kind);
    if (!mounted) return;
    unawaited(OutingNav.replaceWithPage<void>(tripId));
    if (invite == true) unawaited(OutingNav.openInviteFriends<void>(tripId, kind: kind));
    NotificationService.askAtGoodMoment();
  }

  Future<void> _refused(OutingFailure f, JoinGender wanted) async {
    switch (f) {
      case OutingOffline(slow: false):
        AppToast.error(OutingStrings.offlineSaved(kind));
      case OutingGenderRefused(:final joinGender):
        final g = wanted != JoinGender.anyone ? wanted : JoinGender.parse(joinGender);
        AppToast.error(OutingStrings.genderToast(kind, g == JoinGender.anyone ? JoinGender.women : g));
      case OutingInvalidField(:final type) when type == OutingErrorTypes.textNotAllowed:
        AppToast.error(OutingStrings.textNotAllowed);
      case OutingInvalidField() || OutingDatesRefused():
        // A step check made on the phone has no server refusal: it only jumps to the step.
        if (f.refusal != null) _say(f);
      case OutingPlusRequired(:final data) when data.feature == 'womenOnly':
        break;
      case OutingFaceVerifyRequired():
        await FaceGate.handleRefusal(f, FaceGateReason.create(kind), context: context);
      case OutingPlaceRefused(:final type) when type == OutingErrorTypes.placeOutsideCity && c.isEvent:
        AppToast.error(OutingStrings.pickDistrictCity);
      default:
        if (CreateLimits.handles(f)) {
          await CreateLimits.handle(f);
        } else {
          _say(f);
        }
    }
  }

  void _say(OutingFailure f) => ErrorMessages.show(f, action: ErrorAction.create, kind: kind, fallback: OutingStrings.failed);

  Future<void> _nextOrSimilar() async {
    if (_similar.checking.value) return;
    final at = c.step.value;
    final found = await _similar.find(c.draft.value, c.facts.now().toLocal());
    if (!mounted || c.step.value != at) return;
    if (found != null) {
      _similar.shown(found.query);
      await SimilarOutingsSheet.show(context, kind: kind, cityName: found.query.cityName, items: found.items);
      if (!mounted || c.step.value != at) return;
    }
    c.next();
  }

  Widget _question(OutingStepId id) {
    final art = OutingCreateScreen.artOf(id, kind);
    QuestionBlock q(String title, String sub) => QuestionBlock(title: title, sub: sub, art: art, tone: tone);
    final ride = kind == OutingKind.ride;
    return switch (id) {
      OutingStepId.meet => q(RideStrings.meetTitle, RideStrings.meetSub),
      OutingStepId.city when ride => q(RideStrings.destinationTitle, RideStrings.destinationSub),
      OutingStepId.city => q(OutingStrings.whereTitle, OutingStrings.whereSub),
      OutingStepId.place => q(OutingStrings.eventWhereTitle, OutingStrings.eventWhereSub(c.area.district ?? '')),
      OutingStepId.name when kind == OutingKind.event => Obx(() {
          final city = c.city?.name;
          return QuestionBlock(
            title: OutingStrings.nameTitle(kind),
            sub: OutingStrings.nameSub(kind),
            subSpans: city == null
                ? null
                : [
                    const TextSpan(text: OutingStrings.eventNameSubLead),
                    TextSpan(text: '\u{1F4CD} $city', style: TextStyle(fontWeight: FontWeight.w700, color: ListingTone.indigo.text)),
                  ],
            art: art,
            tone: tone,
          );
        }),
      OutingStepId.name => q(OutingStrings.nameTitle(kind), OutingStrings.nameSub(kind)),
      OutingStepId.when => Obx(() => q(OutingStrings.whenTitle(c.city?.name ?? ''), OutingStrings.whenSub)),
      OutingStepId.dateTime when ride => q(RideStrings.whenTitle, RideStrings.whenSub),
      OutingStepId.dateTime => q(OutingStrings.eventWhenTitle, OutingStrings.eventWhenSub),
      OutingStepId.size => q(OutingStrings.seatsTitle, OutingStrings.seatsSub(kind)),
      OutingStepId.who => q(OutingStrings.whoTitle, OutingStrings.whoSub(kind)),
      OutingStepId.visibility => q(OutingStrings.visibilityTitle, OutingStrings.visibilitySub(kind)),
      OutingStepId.about => q(OutingStrings.aboutTitle(kind), OutingStrings.aboutSub),
    };
  }

  Widget _body(OutingStepId id) => switch (id) {
        OutingStepId.meet => const SizedBox.shrink(),
        OutingStepId.city => CityStep(c: c),
        OutingStepId.place => EventCityStep(c: c),
        OutingStepId.name => NameStep(c: c),
        OutingStepId.when => WhenStep(c: c),
        OutingStepId.dateTime when kind == OutingKind.ride => EventDateTimeStep(c: c, tone: tone, countLabel: RideStrings.riders),
        OutingStepId.dateTime => EventDateTimeStep(c: c),
        OutingStepId.size => SizeStep(c: c),
        OutingStepId.who => WhoStep(c: c),
        OutingStepId.visibility => VisibilityStep(c: c),
        OutingStepId.about => AboutStep(c: c),
      };

  Widget _footer(OutingStepId id) {
    switch (id) {
      case OutingStepId.place || OutingStepId.meet:
        return const SizedBox.shrink();
      case OutingStepId.name:
        return ValueListenableBuilder<TextEditingValue>(
          valueListenable: c.nameText,
          builder: (_, v, _) => FlowCta(label: OutingStrings.next, tone: tone, onNext: OutingCreateController.titleValid(v.text) ? c.next : null),
        );
      case OutingStepId.about:
        return AboutFooter(c: c, onCreate: _create);
      case OutingStepId.when || OutingStepId.dateTime:
        return Obx(() => FlowCta(label: OutingStrings.next, tone: tone, loading: _similar.checking.value, onNext: c.canContinue(id) ? _nextOrSimilar : null));
      default:
        return Obx(() => FlowCta(label: OutingStrings.next, tone: tone, onNext: c.canContinue(id) ? c.next : null));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!c.ready.value) {
      return CreateFlowScaffold(tone: tone, title: OutingStrings.createHeader(kind), largeHeader: true, body: const SizedBox.shrink(), footer: const SizedBox.shrink());
    }
    if (c.isEvent && c.gateState.value != EventGateState.ready) {
      return EventLocationStep(c: c);
    }
    final id = c.stepId;
    _precacheNext();
    return PopScope(
      canPop: c.step.value == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) c.back();
      },
      child: id == OutingStepId.meet
          ? RideMeetStep(key: const ValueKey('step_meet'), c: c, onBack: _back)
          : CreateFlowScaffold(
              key: ValueKey('create_${kind.wire}'),
              tone: tone,
              title: OutingStrings.createHeader(kind),
              largeHeader: true,
              stepIndex: c.step.value,
              stepCount: c.steps.length,
              onBack: _back,
              question: KeyedSubtree(key: ValueKey('q_${id.name}'), child: _question(id)),
              body: KeyedSubtree(key: ValueKey('step_${id.name}'), child: _body(id)),
              footer: _footer(id),
            ),
    );
  }
}
