import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../buddy/shared/buddy_result.dart';
import '../../events/event_location_gate.dart';
import '../../events/event_place_search.dart';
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
import '../models/outing_requests.dart';
import '../outing_rules.dart';

enum OutingStepId { city, place, name, when, dateTime, size, who, visibility, about }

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

/// One shell for plans and events (the moved post wizard controller). Plan: city, name, when, size, who, visibility,
/// about. Event (RC-3): place, name, dateTime, size, who, visibility, about, after the location gate.
class OutingCreateController extends GetxController {
  OutingCreateController({
    required this.kind,
    OutingRepository? repository,
    OutingDraftStore? drafts,
    this.facts = const SocialMeFacts(),
    EventLocationGate? gate,
    EventPlaceSearch? placeSearch,
    Future<void> Function(GeoPoint point)? saveEventCity,
  })  : _repo = repository ?? OutingRepository.instance,
        _drafts = drafts ?? OutingDraftStore.instance,
        _gate = gate,
        _search = placeSearch,
        _saveEventCity = saveEventCity ?? _defaultSaveEventCity;

  static const Duration textIdle = Duration(milliseconds: 500);
  static const Duration saveDelay = Duration(milliseconds: 300);

  static List<OutingStepId> stepsFor(OutingKind kind) => kind == OutingKind.event
      ? const [OutingStepId.place, OutingStepId.name, OutingStepId.dateTime, OutingStepId.size, OutingStepId.who, OutingStepId.visibility, OutingStepId.about]
      : const [OutingStepId.city, OutingStepId.name, OutingStepId.when, OutingStepId.size, OutingStepId.who, OutingStepId.visibility, OutingStepId.about];

  final OutingKind kind;
  final CreateFacts facts;
  final OutingRepository _repo;
  final OutingDraftStore _drafts;
  EventLocationGate? _gate;
  EventPlaceSearch? _search;
  final Future<void> Function(GeoPoint point) _saveEventCity;

  late final List<OutingStepId> steps = stepsFor(kind);
  late final draft = Rx<OutingDraft>(OutingDraft.fresh(kind));
  final step = 0.obs;
  final ready = false.obs;
  final busy = false.obs;
  final resolving = false.obs;
  final placeFailed = false.obs;
  late final gateState = Rx<EventGateState>(kind == OutingKind.event ? EventGateState.checking : EventGateState.ready);

  /// Set after a `PlusRequired` at submit: the Who step shows the Plus line.
  final plusPrompt = false.obs;

  /// Server text refusal shown under the field of that step (name or about).
  final fieldError = Rxn<OutingStepId>();

  final nameText = TextEditingController();
  final aboutText = TextEditingController();

  GeoPoint? _devicePoint;
  Timer? _textTimer;
  Timer? _saveTimer;
  bool _syncing = false;

  EventLocationGate get gate => _gate ??= EventLocationGate();
  EventPlaceSearch get placeSearch => _search ??= EventPlaceSearch();

  OutingStepId get stepId => steps[step.value.clamp(0, steps.length - 1)];
  bool get isLast => step.value >= steps.length - 1;
  bool get isEvent => kind == OutingKind.event;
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
    if (r case BuddyOk(:final value)) SocialMeController.maybe?.applyEventCity(value.eventCity);
  }

  @override
  void onInit() {
    super.onInit();
    nameText.addListener(_onText);
    aboutText.addListener(_onText);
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
    _search?.cancel();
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
    if (out.isEvent) {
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
    if (title == d.title && about == d.about) return;
    _set(d.copyWith(
      title: title,
      titleEdited: d.titleEdited || (title != d.title && title != d.autoTitle),
      about: about,
      aboutEdited: d.aboutEdited || (about != d.about && about != d.autoAbout()),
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
      OutingStepId.city => d.city != null,
      OutingStepId.place => d.place != null && !resolving.value,
      OutingStepId.name => titleValid(id == stepId ? nameText.text : d.title),
      OutingStepId.when => d.whenReady(now.toLocal()),
      OutingStepId.dateTime => d.eventDate != null && d.eventMinutes != null && EventTimeRules.isValid(d.eventDate!, d.eventMinutes!, now),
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

  // Step 1 (plan).

  void pickCity(TripCityModel c) {
    if (!c.isReady) return;
    final d = draft.value;
    _set(d.copyWith(city: OutingCity(key: c.cityKey, name: c.name, state: c.stateName)));
  }

  bool isPickedCity(TripCityModel c) => draft.value.city?.key == c.cityKey;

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

  void quickDay(String id) => setEventDate(EventTimeRules.dayOf(id, facts.now()));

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
    if (out.state == EventGateState.ready && out.city != null && out.point != null) {
      _devicePoint = out.point;
      final d = draft.value;
      if (d.city?.key != out.city!.key) {
        _set(d.copyWith(city: out.city, clearPlace: true));
        if (step.value > 0) goToIndex(0);
      }
      unawaited(_saveEventCity(out.point!).catchError((Object _) {}));
    }
    gateState.value = out.state;
  }

  // Event place (E2).

  Future<OutingFailure?> pickPlace(EventPlaceCandidate c) async {
    final city = draft.value.city;
    if (city == null || resolving.value) return null;
    _set(draft.value.copyWith(place: c.toDraft()));
    return _resolve();
  }

  Future<OutingFailure?> _resolve() async {
    final city = draft.value.city;
    final p = draft.value.place;
    if (city == null || p == null) return null;
    resolving.value = true;
    placeFailed.value = false;
    try {
      final r = await _repo.resolvePlace(p.body(city.key));
      if (isClosed) return null;
      switch (r) {
        case OutingOk(:final value):
          if (draft.value.place?.id == p.id) _set(draft.value.copyWith(place: p.withRef(value)));
          return null;
        case OutingErr(:final failure):
          placeFailed.value = true;
          if (failure is OutingPlaceRefused) _set(draft.value.copyWith(clearPlace: true));
          return failure;
      }
    } finally {
      resolving.value = false;
    }
  }

  // Submit.

  CreateOutingBody? body() {
    final d = draft.value;
    final title = TripNameRules.clean(d.title);
    final about = d.about.trim();
    final v = d.visibility;
    if (v == null) return null;
    if (!isEvent) {
      final when = d.when;
      final c = d.city;
      if (when == null || c == null) return null;
      return CreateOutingBody.plan(
          clientTripId: d.clientTripId, title: title, about: about, seats: d.seats, joinGender: d.joinGender, visibility: v, cityKey: c.key, when: when);
    }
    final day = d.eventDate;
    final m = d.eventMinutes;
    final ref = d.place?.placeRef;
    final point = _devicePoint;
    if (day == null || m == null || ref == null || point == null) return null;
    return CreateOutingBody.event(
      clientTripId: d.clientTripId,
      title: title,
      about: about,
      seats: d.seats,
      joinGender: d.joinGender,
      visibility: v,
      eventAt: EventTimeRules.eventAt(day, m),
      placeRef: ref,
      devicePoint: point,
    );
  }

  Future<OutingCreateResult> submit() async {
    if (busy.value) return const OutingCreateBusy();
    commitText();
    busy.value = true;
    final wanted = draft.value.joinGender;
    try {
      if (isEvent) {
        if (_devicePoint == null) {
          goToIndex(0);
          return const OutingCreateRefused(OutingPlaceRefused(OutingErrorTypes.locationRequired, 409));
        }
        final p = draft.value.place;
        if (p != null && !p.usableAt(facts.now())) {
          final f = await _resolve();
          if (f != null) {
            goTo(OutingStepId.place);
            return OutingCreateRefused(f);
          }
        }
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
    'when': OutingStepId.when,
    'eventAt': OutingStepId.dateTime,
    'placeRef': OutingStepId.place,
    'devicePoint': OutingStepId.place,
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
        final id = _fields[field];
        if (id != null && steps.contains(id)) {
          goTo(id);
          if (type == OutingErrorTypes.textNotAllowed || type == OutingErrorTypes.textTooLong) fieldError.value = id;
        }
      case OutingPlaceRefused():
        _set(draft.value.copyWith(clearPlace: true));
        if (isEvent) goTo(OutingStepId.place);
      case OutingDatesRefused():
        goTo(isEvent ? OutingStepId.dateTime : OutingStepId.when);
      default:
        break;
    }
  }
}
