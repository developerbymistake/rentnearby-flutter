import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../buddy/shared/buddy_result.dart';
import '../../events/event_location_gate.dart';
import '../../events/event_time_rules.dart';
import '../../owner_core/plan/plan_card_state.dart';
import '../../plan_limits/item_limit_sheet.dart';
import '../../social/shared/data/social_me_api.dart';
import '../../social/shared/social_me_controller.dart';
import '../../trip/models/trip_city_model.dart';
import '../../trip/utils/trip_name_rules.dart';
import '../create/outing_draft.dart';
import '../create/plan_quick_picks.dart';
import '../create/who_rule.dart';
import '../data/outing_draft_store.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';
import '../models/outing_requests.dart';
import '../outing_rules.dart';
import '../outing_strings.dart';
import '../../rides/create/ride_meet_rules.dart';

enum OutingStepId { meet, city, place, name, when, dateTime, size, who, visibility, about }

/// Creator facts the Who step needs; read inside `Obx` so a purchase unlocks Women in place.
abstract class CreateFacts {
  String? get gender;
  bool get hasWomenOnly;
  PlanCardState get planState;
  bool get canUpgrade;
  bool get purchasePending;
  bool get paused;
  DateTime now();
}

class SocialMeFacts implements CreateFacts {
  const SocialMeFacts();

  @override
  String? get gender => SocialMeController.maybe?.me.value?.profile?.gender;

  @override
  bool get hasWomenOnly => SocialMeController.maybe?.me.value?.itemLimits.genderOnlyTrips ?? false;

  @override
  PlanCardState get planState => SocialMeController.maybe?.me.value?.itemLimits.planState ?? PlanCardState.unknown;

  @override
  bool get canUpgrade {
    final l = SocialMeController.maybe?.me.value?.itemLimits;
    return l == null || l.isUnknown || l.canUpgrade;
  }

  @override
  bool get purchasePending => LimitFacts.read().pending;

  @override
  bool get paused => LimitFacts.read().paused;

  @override
  DateTime now() => SocialMeController.maybe?.serverNow() ?? DateTime.now().toUtc();
}

sealed class OutingCreateResult {
  const OutingCreateResult();
}

class OutingCreated extends OutingCreateResult {
  const OutingCreated(this.page);

  final OutingPage page;
}

class OutingCreateRefused extends OutingCreateResult {
  const OutingCreateRefused(this.failure, {this.wanted = JoinGender.anyone});

  final OutingFailure failure;

  /// The Who choice that was sent (for the gender toast).
  final JoinGender wanted;
}

class OutingCreateBusy extends OutingCreateResult {
  const OutingCreateBusy();
}

/// One shell for plans, events and rides (the moved post wizard controller). Plan: city, name, when, size, who, visibility,
/// about. Event: place (a city of the device district), name, dateTime, who, visibility, about, after the location gate.
/// Ride: meet (Photon pin + landmark), city (destination), name, dateTime (date, time, riders), who, visibility, about.
class OutingCreateController extends GetxController {
  OutingCreateController({
    required this.kind,
    OutingRepository? repository,
    OutingDraftStore? drafts,
    this.facts = const SocialMeFacts(),
    EventLocationGate? gate,
    Future<void> Function(GeoPoint point)? saveEventCity,
  })  : _repo = repository ?? OutingRepository.instance,
        _drafts = drafts ?? OutingDraftStore.instance,
        _gate = gate,
        _saveEventCity = saveEventCity ?? _defaultSaveEventCity;

  static const Duration textIdle = Duration(milliseconds: 500);
  static const Duration saveDelay = Duration(milliseconds: 300);

  static List<OutingStepId> stepsFor(OutingKind kind) => switch (kind) {
        OutingKind.event => const [OutingStepId.place, OutingStepId.name, OutingStepId.dateTime, OutingStepId.who, OutingStepId.visibility, OutingStepId.about],
        OutingKind.ride => const [OutingStepId.meet, OutingStepId.city, OutingStepId.name, OutingStepId.dateTime, OutingStepId.who, OutingStepId.visibility, OutingStepId.about],
        OutingKind.plan => const [OutingStepId.city, OutingStepId.name, OutingStepId.when, OutingStepId.size, OutingStepId.who, OutingStepId.visibility, OutingStepId.about],
      };

  final OutingKind kind;
  final CreateFacts facts;
  final OutingRepository _repo;
  final OutingDraftStore _drafts;
  EventLocationGate? _gate;
  final Future<void> Function(GeoPoint point) _saveEventCity;

  late final List<OutingStepId> steps = stepsFor(kind);
  late final draft = Rx<OutingDraft>(OutingDraft.fresh(kind));
  final step = 0.obs;
  final ready = false.obs;
  final busy = false.obs;
  late final gateState = Rx<EventGateState>(kind == OutingKind.event ? EventGateState.checking : EventGateState.ready);

  /// Set after a `PlusRequired` at submit: the Who step shows the Plus line.
  final plusPrompt = false.obs;

  /// Server text refusal shown under the field of that step (name or about).
  final fieldError = Rxn<OutingStepId>();
  String fieldErrorLine = OutingStrings.textNotAllowed;

  final nameText = TextEditingController();
  final aboutText = TextEditingController();
  final landmarkText = TextEditingController();

  GeoPoint? _devicePoint;
  Timer? _textTimer;
  Timer? _saveTimer;
  bool _syncing = false;

  EventLocationGate get gate => _gate ??= EventLocationGate();

  /// The district of the device point and its cities (the event "where" step), set by the gate.
  DistrictCities get area => _area;
  DistrictCities _area = const DistrictCities();

  OutingStepId get stepId => steps[step.value.clamp(0, steps.length - 1)];
  bool get isLast => step.value >= steps.length - 1;
  bool get isEvent => kind == OutingKind.event;
  bool get isRide => kind == OutingKind.ride;
  GeoPoint? get devicePoint => _devicePoint;
  OutingRepository get repository => _repo;
  OutingCity? get city => draft.value.city;

  WhoView get who => WhoView(
        gender: facts.gender,
        hasPlus: facts.hasWomenOnly,
        planState: facts.planState,
        canUpgrade: facts.canUpgrade,
        pending: facts.purchasePending,
        paused: facts.paused,
      );

  static Future<void> _defaultSaveEventCity(GeoPoint p) async {
    final r = await const SocialMeApi().setEventCity(p);
    if (r case BuddyOk(:final value)) SocialMeController.maybe?.applyEventCity(value);
  }

  @override
  void onInit() {
    super.onInit();
    nameText.addListener(_onText);
    aboutText.addListener(_onText);
    landmarkText.addListener(_onText);
    final me = SocialMeController.maybe;
    if (me != null && facts is SocialMeFacts) _meWorker = ever(me.me, (_) => reconcileWho());
    _restore();
  }

  Worker? _meWorker;

  @override
  void onClose() {
    _meWorker?.dispose();
    if (ready.value && !_done) commitText();
    _textTimer?.cancel();
    _saveTimer?.cancel();
    if (ready.value && !_done) _drafts.save(kind, draft.value.toStore()).ignore();
    nameText.dispose();
    aboutText.dispose();
    landmarkText.dispose();
    super.onClose();
  }

  bool _done = false;

  Future<void> _restore() async {
    OutingDraft? d;
    try {
      d = OutingDraft.fromStore(await _drafts.read(kind), kind);
    } catch (_) {
      d = null;
    }
    if (isClosed) return;
    d = _sanitize(d ?? OutingDraft.fresh(kind));
    draft.value = d;
    _syncing = true;
    nameText.text = d.title;
    aboutText.text = d.about;
    landmarkText.text = d.meetLandmark;
    _syncing = false;
    step.value = _firstOpenStep(d.step.clamp(0, steps.length - 1));
    ready.value = true;
    _enterStep();
    if (isEvent) unawaited(runGate(ask: false));
  }

  OutingDraft _sanitize(OutingDraft d) {
    final now = facts.now();
    var out = d;
    if (out.dateMode == OutingDateMode.exact && out.start != null && !out.rangeValid(now.toLocal())) out = out.copyWith(clearRange: true);
    if (out.kind.isTimed) {
      final day = out.eventDate;
      if (day != null && !EventTimeRules.dayAllowed(day, now)) out = out.copyWith(clearEventTime: true);
    }
    return out;
  }

  int _firstOpenStep(int wanted) {
    for (var i = 0; i < wanted; i++) {
      if (!canContinue(steps[i])) return i;
    }
    return wanted;
  }

  // Text.

  void _onText() {
    if (_syncing) return;
    if (fieldError.value != null) fieldError.value = null;
    _textTimer?.cancel();
    _textTimer = Timer(textIdle, commitText);
  }

  /// Takes the live text into the draft (step change, blur, 500 ms idle, submit).
  void commitText() {
    _textTimer?.cancel();
    final d = draft.value;
    final title = nameText.text;
    final about = aboutText.text;
    final landmark = landmarkText.text;
    if (title == d.title && about == d.about && landmark == d.meetLandmark) return;
    _set(d.copyWith(
      title: title,
      titleEdited: d.titleEdited || (title != d.title && title != d.autoTitle),
      about: about,
      aboutEdited: d.aboutEdited || (about != d.about && about != d.autoAbout()),
      meetLandmark: landmark,
    ));
  }

  void _setText(TextEditingController c, String text) {
    if (c.text == text) return;
    _syncing = true;
    c.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    _syncing = false;
  }

  void _enterStep() {
    final d = draft.value;
    switch (stepId) {
      case OutingStepId.name when !d.titleEdited && d.autoTitle.isNotEmpty:
        _setText(nameText, d.autoTitle);
        _set(d.copyWith(title: d.autoTitle));
      case OutingStepId.about when !d.aboutEdited:
        final auto = d.autoAbout();
        _setText(aboutText, auto);
        _set(d.copyWith(about: auto));
      default:
        break;
    }
  }

  // Draft.

  void _set(OutingDraft d) {
    draft.value = d;
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, () => _drafts.save(kind, draft.value.toStore()).ignore());
  }

  void edit(OutingDraft Function(OutingDraft d) change) => _set(change(draft.value));

  static bool titleValid(String raw) {
    final t = TripNameRules.clean(raw);
    return OutingRules.isValidTitle(t) && TripNameRules.isValid(t);
  }

  bool canContinue(OutingStepId id) {
    final d = draft.value;
    final now = facts.now();
    return switch (id) {
      OutingStepId.meet => meetReady(id == stepId ? landmarkText.text : d.meetLandmark),
      OutingStepId.city => d.city != null,
      OutingStepId.place => d.city != null,
      OutingStepId.name => titleValid(id == stepId ? nameText.text : d.title),
      OutingStepId.when => d.whenReady(now.toLocal()),
      OutingStepId.dateTime =>
        d.eventDate != null && d.eventMinutes != null && EventTimeRules.isValid(d.eventDate!, d.eventMinutes!, now) && OutingRules.isValidSeats(d.seats),
      OutingStepId.size => OutingRules.isValidSeats(d.seats),
      OutingStepId.who => who.allows(d.joinGender) || !who.known,
      OutingStepId.visibility => d.visibility != null,
      OutingStepId.about => (id == stepId ? aboutText.text : d.about).trim().length <= OutingRules.aboutMax,
    };
  }

  void next() {
    commitText();
    if (!canContinue(stepId) || isLast) return;
    goToIndex(step.value + 1);
  }

  /// false when on the first step (the screen pops; the draft stays on the phone).
  bool back() {
    commitText();
    if (step.value <= 0) return false;
    goToIndex(step.value - 1);
    return true;
  }

  void goTo(OutingStepId id) {
    final i = steps.indexOf(id);
    if (i >= 0) goToIndex(i);
  }

  void goToIndex(int i) {
    commitText();
    step.value = i.clamp(0, steps.length - 1);
    _set(draft.value.copyWith(step: step.value));
    _enterStep();
  }

  // Step 1 (ride): the meeting point.

  bool meetReady(String landmark) {
    final d = draft.value;
    final p = d.meetPoint;
    return d.hasMeetPlace && p != null && RideMeetRules.inIndia(p) && RideMeetRules.nameValid(d.meetName) && RideMeetRules.landmarkValid(landmark);
  }

  /// A Photon pick: the place, its district and state, the pin on its point. false outside India.
  bool pickMeetPlace({required String name, String? district, String? state, required GeoPoint point}) {
    if (!RideMeetRules.inIndia(point) || name.trim().isEmpty) return false;
    _set(draft.value.copyWith(meetPlace: name.trim(), meetArea: district, meetState: state, meetPoint: point));
    return true;
  }

  /// A map tap: the pin lands anywhere in India, as on the stay pin page; [nameMeetPin] fills its address. false outside India.
  bool dropMeetPin(GeoPoint point) {
    if (!RideMeetRules.inIndia(point)) return false;
    _set(draft.value.copyWith(meetPoint: point, clearPlace: true));
    return true;
  }

  /// The address of a dropped pin (first three parts, as stay does); an answer for an older pin is ignored.
  void nameMeetPin(GeoPoint point, {required String address, String? district}) {
    final line = address.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).take(3).join(', ');
    if (line.isEmpty || !identical(draft.value.meetPoint, point)) return;
    _set(draft.value.copyWith(meetPlace: line, meetArea: district));
  }

  void clearMeetPlace() => _set(draft.value.copyWith(clearMeet: true));

  // Step 1 (plan), step 2 (ride destination).

  void pickCity(TripCityModel c) {
    if (!c.isReady) return;
    final d = draft.value;
    _set(d.copyWith(city: OutingCity(key: c.cityKey, name: c.name, state: c.stateName), clearSpot: true));
  }

  void pickSpot(TripCityModel c, OutingSpot spot) {
    if (!c.isReady) return;
    _set(draft.value.copyWith(city: OutingCity(key: c.cityKey, name: c.name, state: c.stateName), spot: spot));
  }

  bool isPickedCity(TripCityModel c) => draft.value.spot == null && draft.value.city?.key == c.cityKey;

  // Step 1 (event): the city is the venue; a city without spots counts too.

  void pickVenue(TripCityModel c) => _set(draft.value.copyWith(city: OutingCity(key: c.cityKey, name: c.name, state: c.stateName)));

  // Step 3 (plan).

  void setDateMode(OutingDateMode m) {
    if (draft.value.dateMode != m) _set(draft.value.copyWith(dateMode: m));
  }

  void setRange(DateTime start, DateTime end) =>
      _set(draft.value.copyWith(dateMode: OutingDateMode.exact, start: DateTime(start.year, start.month, start.day), end: DateTime(end.year, end.month, end.day)));

  void quickRange(String id) {
    final r = PlanQuickPicks.of(id, facts.now().toLocal());
    setRange(r.start, r.end);
  }

  void setMonths(int n) => _set(draft.value.copyWith(dateMode: OutingDateMode.rough, months: n.clamp(OutingRules.windowMonthsMin, OutingRules.windowMonthsMax)));

  // Step 3 (event).

  void setEventDate(DateTime day) {
    final now = facts.now();
    final d = DateTime(day.year, day.month, day.day);
    if (!EventTimeRules.dayAllowed(d, now)) return;
    final m = EventTimeRules.timeFor(d, now, chosen: draft.value.eventMinutes);
    _set(draft.value.copyWith(eventDate: d, eventMinutes: m));
  }


  /// false when the time is too soon (the step shows the line under the fields).
  bool setEventMinutes(int minutes) {
    _set(draft.value.copyWith(eventMinutes: minutes));
    final day = draft.value.eventDate;
    return day == null || EventTimeRules.isValid(day, minutes, facts.now());
  }

  // Step 4.

  void setSeats(int n) {
    if (OutingRules.isValidSeats(n) && n != draft.value.seats) _set(draft.value.copyWith(seats: n));
  }

  // Step 5.

  WhoTap pickWho(JoinGender g) {
    final t = who.tap(g);
    if (t == WhoTap.selected) {
      plusPrompt.value = false;
      _set(draft.value.copyWith(joinGender: g));
    } else if (t == WhoTap.needsPlus) {
      plusPrompt.value = true;
    }
    return t;
  }

  /// Keeps the choice legal when the profile or Plus changes while the flow is open.
  void reconcileWho() {
    final g = draft.value.joinGender;
    if (g != JoinGender.anyone && who.known && !who.allows(g)) _set(draft.value.copyWith(joinGender: JoinGender.anyone));
  }

  // Step 6.

  void setVisibility(OutingVisibility v) => _set(draft.value.copyWith(visibility: v));

  // Step 7.

  /// Adds a write line at the caret (or the end), within the 500 limit; the chip goes after use.
  void insertChip(String line) {
    final d = draft.value;
    if (d.usedChips.contains(line)) return;
    final v = aboutText.value;
    final text = v.text;
    final at = v.selection.isValid ? v.selection.extentOffset.clamp(0, text.length) : text.length;
    final before = text.substring(0, at);
    final after = text.substring(at);
    final lead = before.isEmpty || before.endsWith('\n') ? '' : '\n';
    final insert = '$lead$line: ';
    final next = '$before$insert$after';
    if (next.length > OutingRules.aboutMax) return;
    aboutText.value = TextEditingValue(text: next, selection: TextSelection.collapsed(offset: before.length + insert.length));
    _set(draft.value.copyWith(about: next, aboutEdited: true, usedChips: [...d.usedChips, line]));
  }

  // Event location gate (E1, E1b, E1c).

  /// True while the running gate check came from a tap on Allow location (E1 stays on screen with the CTA spinner).
  bool get gateAsking => _gateAsking;
  bool _gateAsking = false;

  /// Server or connection line of the last failed district read.
  String? get gateDetail => _gateDetail;
  String? _gateDetail;

  Future<void> runGate({required bool ask}) async {
    if (!isEvent) return;
    _gateAsking = ask;
    gateState.value = EventGateState.checking;
    EventGateOutcome out;
    try {
      out = await gate.check(ask: ask);
    } catch (_) {
      out = const EventGateOutcome(EventGateState.tryAgain);
    }
    if (isClosed) return;
    _gateDetail = out.message;
    final cities = out.cities;
    if (out.state == EventGateState.ready && cities != null && out.point != null) {
      _devicePoint = out.point;
      _area = cities;
      final picked = draft.value.city;
      if (picked == null || !cities.items.any((c) => c.cityKey == picked.key)) {
        if (picked != null) _set(draft.value.copyWith(clearCity: true));
        if (step.value > 0) goToIndex(0);
      }
      unawaited(_saveEventCity(out.point!).catchError((Object _) {}));
    }
    gateState.value = out.state;
  }

  // Submit.

  CreateOutingBody? body() {
    final d = draft.value;
    final title = TripNameRules.clean(d.title);
    final about = d.about.trim();
    final v = d.visibility;
    if (v == null) return null;
    if (isRide) {
      final day = d.eventDate;
      final m = d.eventMinutes;
      final c = d.city;
      final p = d.meetPoint;
      if (day == null || m == null || c == null || p == null || !d.hasMeetPlace) return null;
      return CreateOutingBody.ride(
        clientTripId: d.clientTripId,
        title: title,
        about: about,
        seats: d.seats,
        joinGender: d.joinGender,
        visibility: v,
        cityKey: c.key,
        spotId: d.spot?.spotId,
        eventAt: EventTimeRules.eventAt(day, m),
        meet: MeetPointBody(name: d.meetName, detail: d.meetDetail, landmark: RideMeetRules.clean(d.meetLandmark), point: p),
      );
    }
    if (!isEvent) {
      final when = d.when;
      final c = d.city;
      if (when == null || c == null) return null;
      return CreateOutingBody.plan(
          clientTripId: d.clientTripId, title: title, about: about, seats: d.seats, joinGender: d.joinGender, visibility: v, cityKey: c.key, spotId: d.spot?.spotId, when: when);
    }
    final day = d.eventDate;
    final m = d.eventMinutes;
    final venue = d.city;
    final point = _devicePoint;
    if (day == null || m == null || venue == null || point == null) return null;
    return CreateOutingBody.event(
      clientTripId: d.clientTripId,
      title: title,
      about: about,
      seats: d.seats,
      joinGender: d.joinGender,
      visibility: v,
      eventAt: EventTimeRules.eventAt(day, m),
      cityKey: venue.key,
      devicePoint: point,
    );
  }

  Future<OutingCreateResult> submit() async {
    if (busy.value) return const OutingCreateBusy();
    commitText();
    busy.value = true;
    final wanted = draft.value.joinGender;
    try {
      if (isEvent && _devicePoint == null) {
        goToIndex(0);
        return const OutingCreateRefused(OutingPlaceRefused(OutingErrorTypes.locationRequired, 409));
      }
      for (final id in steps) {
        if (!canContinue(id)) {
          goTo(id);
          return OutingCreateRefused(OutingInvalidField(OutingErrorTypes.invalidPlan, 400, field: id.name));
        }
      }
      final b = body();
      if (b == null) return const OutingCreateRefused(OutingUnknown());
      final r = await _repo.create(b);
      switch (r) {
        case OutingOk(:final value):
          _done = true;
          _textTimer?.cancel();
          _saveTimer?.cancel();
          await _drafts.clear(kind).catchError((Object _) {});
          final me = SocialMeController.maybe;
          if (me != null) unawaited(me.invalidate());
          return OutingCreated(value);
        case OutingErr(:final failure):
          _apply(failure);
          return OutingCreateRefused(failure, wanted: wanted);
      }
    } finally {
      busy.value = false;
    }
  }

  static const Map<String, OutingStepId> _fields = {
    'title': OutingStepId.name,
    'about': OutingStepId.about,
    'seats': OutingStepId.size,
    'joinGender': OutingStepId.who,
    'visibility': OutingStepId.visibility,
    'cityKey': OutingStepId.city,
    'spotId': OutingStepId.city,
    'when': OutingStepId.when,
    'eventAt': OutingStepId.dateTime,
    'devicePoint': OutingStepId.place,
    'meet': OutingStepId.meet,
    'meetLandmark': OutingStepId.meet,
  };

  void _apply(OutingFailure f) {
    switch (f) {
      case OutingPlusRequired():
        _set(draft.value.copyWith(joinGender: JoinGender.anyone));
        plusPrompt.value = true;
        goTo(OutingStepId.who);
      case OutingGenderRefused():
        _set(draft.value.copyWith(joinGender: JoinGender.anyone));
        goTo(OutingStepId.who);
      case OutingInvalidField(:final field, :final type):
        // An event has no city or size step: they live on the place and date steps.
        var id = _fields[field];
        if (isEvent && id == OutingStepId.city) id = OutingStepId.place;
        if (kind.isTimed && id == OutingStepId.size) id = OutingStepId.dateTime;
        if (id != null && steps.contains(id)) {
          if (field == 'spotId') _set(draft.value.copyWith(clearCity: true));
          // The place name came from the search: it is picked again, never typed.
          if (field == 'meet') clearMeetPlace();
          goTo(id);
          if (field != 'meet' && (type == OutingErrorTypes.textNotAllowed || type == OutingErrorTypes.textTooLong)) {
            fieldErrorLine = type == OutingErrorTypes.textTooLong ? ErrorMessages.textTooLong : OutingStrings.textNotAllowed;
            fieldError.value = id;
          }
        }
      case OutingPlaceRefused(:final type):
        if (isEvent) {
          _set(draft.value.copyWith(clearCity: true));
          goTo(OutingStepId.place);
          // The offered list was wrong for this phone: read the district cities again.
          if (type == OutingErrorTypes.placeOutsideCity) unawaited(runGate(ask: false));
        }
      case OutingDatesRefused():
        goTo(kind.isTimed ? OutingStepId.dateTime : OutingStepId.when);
      default:
        break;
    }
  }
}
