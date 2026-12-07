import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../trip/data/trip_travel_repository.dart';
import '../../trip/utils/trip_clock.dart';
import '../data/outing_errors.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_rules.dart';
import '../outing_strings.dart';
import 'outing_travel.dart';
import 'people_sheet.dart';
import 'travel_quick_picks.dart';
import 'travel_refusals.dart';
import 'travel_strings.dart';

/// Route of `OutingRouteNames.travelDetails` (`{tripId, purpose}`): loads the outing, then the screen; pops `true` after a save.
class TravelDetailsRoute extends StatefulWidget {
  const TravelDetailsRoute({super.key, required this.tripId, required this.purpose});

  final String? tripId;
  final TravelPurpose purpose;

  static TravelPurpose purposeOf(Object? raw) => TravelPurpose.values.firstWhere((p) => p.name == raw, orElse: () => TravelPurpose.edit);

  @override
  State<TravelDetailsRoute> createState() => _TravelDetailsRouteState();
}

class _TravelDetailsRouteState extends State<TravelDetailsRoute> {
  OutingTravel? _travel;
  OutingFailure? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.tripId;
    if (id == null) {
      setState(() => _failure = const OutingNotFound(OutingErrorTypes.tripNotFound, 404));
      return;
    }
    setState(() => _failure = null);
    final r = await OutingTravel.load(id);
    if (!mounted) return;
    setState(() {
      _travel = r.valueOrNull;
      _failure = r.failureOrNull;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = _travel;
    if (t != null) return TravelDetailsScreen(travel: t, purpose: widget.purpose);
    final tone = widget.purpose == TravelPurpose.taxi ? OutingLook.plan : OutingLook.stays;
    final f = _failure;
    return CreateFlowScaffold(
      tone: tone,
      largeHeader: widget.purpose == TravelPurpose.stay,
      title: TravelDetailsScreen.titleOf(widget.purpose),
      body: Center(
        child: f == null
            ? KitDots(color: tone.g2)
            : Padding(
                padding: DS.all(24),
                child: StateCard.error(
                  title: OutingStrings.failed,
                  message: f is OutingOffline ? TravelStrings.offline : OutingStrings.failed,
                  actionLabel: OutingStrings.retry,
                  onAction: _load,
                  layout: StateLayout.plain,
                ),
              ),
      ),
      footer: const SizedBox.shrink(),
    );
  }
}

/// Travel details (frames 14f taxi, 14k stay, D1 dates target): the real dates of a rough plan and, for a stay or an
/// edit, who is going. Writes ONLY through `PUT /trips/{id}/travel`. Pops `true` after a save.
class TravelDetailsScreen extends StatefulWidget {
  const TravelDetailsScreen({super.key, required this.travel, required this.purpose, this.repo = const TripTravelRepository(), this.today});

  final OutingTravel travel;
  final TravelPurpose purpose;
  final TripTravelRepository repo;
  final DateTime? today;

  static const Key dateFieldKey = ValueKey('travel_dates_field');
  static const Key continueKey = FlowCta.nextKey;
  static const Key infoKey = ValueKey('travel_rough_info');

  static String titleOf(TravelPurpose p) => switch (p) {
        TravelPurpose.taxi => TravelStrings.requestTaxi,
        TravelPurpose.stay => TravelStrings.findStay,
        TravelPurpose.edit => OutingStrings.dates,
      };

  @override
  State<TravelDetailsScreen> createState() => _TravelDetailsScreenState();
}

class _TravelDetailsScreenState extends State<TravelDetailsScreen> {
  late OutingTravel _t = widget.travel;
  late DateTime? _start = _t.start;
  late DateTime? _end = _t.end;
  late int _adults = _t.adults;
  late int _children = _t.children;
  bool _saving = false;

  DateTime get _today => TripClock.dateOnly(widget.today ?? TripClock.today());

  bool get _taxi => widget.purpose == TravelPurpose.taxi;

  bool get _event => _t.card.isTimed;

  bool get _showPeople => !_taxi;

  /// Find stay's own look: big header and the red * on what Continue needs.
  bool get _stay => widget.purpose == TravelPurpose.stay;

  bool get _showDates => !_event;

  ListingTone get _tone => widget.purpose == TravelPurpose.stay ? OutingLook.stays : OutingLook.plan;

  String get _art => widget.purpose == TravelPurpose.stay ? ListingArt.camping : ListingArt.calendar;

  bool get _datesValid {
    if (!_showDates) return true;
    final s = _start, e = _end;
    return s != null && e != null && OutingRules.isValidExactRange(s, e, _today);
  }

  bool get _canSave => !_saving && _datesValid && OutingRules.isValidParty(_adults, _children);

  bool get _unchanged =>
      (!_showDates || _t.hasDates) &&
      _start == _t.start &&
      _end == _t.end &&
      (!_showPeople || (_t.hasPeople && _adults == _t.adults && _children == _t.children));

  Future<void> _pickRange() async {
    final first = _today;
    final picked = await RangeCalendarPage.open(
      context,
      RangeCalendarPage(
        tone: _tone,
        initialStart: _start != null && !_start!.isBefore(first) ? _start : null,
        initialEnd: _start != null && !_start!.isBefore(first) ? _end : null,
        first: first,
        last: first.add(const Duration(days: OutingRules.exactStartAheadDays)),
        maxNights: OutingRules.maxNights,
        title: TravelStrings.selectRange,
        saveLabel: OutingStrings.save,
        tooLongNote: (last) => OutingStrings.maxNightsLine(TravelStrings.day(last)),
        formatRange: TravelStrings.range,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _start = picked.start;
      _end = picked.end;
    });
  }

  void _quick(QuickPick p) {
    final r = TravelQuickPicks.of(p.id, _today);
    if (r == null) return;
    setState(() {
      _start = r.start;
      _end = r.end;
    });
  }

  Future<void> _save() async {
    if (!_canSave) return;
    if (_unchanged) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _saving = true);
    final r = await widget.repo.save(
      _t.tripId,
      version: _t.version,
      adults: _adults,
      children: _children,
      start: _showDates ? _start : null,
      end: _showDates ? _end : null,
    );
    if (!mounted) return;
    switch (r) {
      case OutingOk<OutingPage>():
        Navigator.of(context).pop(true);
      case OutingErr<OutingPage>(:final failure):
        setState(() => _saving = false);
        TravelRefusals.show(failure, kind: _t.kind);
        if (failure is OutingVersionConflict) await _reload();
    }
  }

  Future<void> _reload() async {
    final r = await OutingTravel.load(_t.tripId, force: true);
    final fresh = r.valueOrNull;
    if (fresh == null || !mounted) return;
    setState(() => _t = fresh);
  }

  QuestionBlock _question() => switch (widget.purpose) {
        TravelPurpose.taxi => QuestionBlock(title: OutingStrings.taxiWhenTitle, sub: OutingStrings.taxiWhenSub, art: _art, tone: _tone),
        TravelPurpose.stay => QuestionBlock(title: OutingStrings.stayWhenTitle, sub: OutingStrings.stayWhenSub, art: _art, tone: _tone),
        TravelPurpose.edit => QuestionBlock(title: TravelStrings.editDates, sub: TravelStrings.editSub, art: _art, tone: _tone),
      };

  @override
  Widget build(BuildContext context) {
    final rough = _t.rough;
    return CreateFlowScaffold(
      tone: _tone,
      largeHeader: _stay,
      title: TravelDetailsScreen.titleOf(widget.purpose),
      onBack: () => Get.back<bool>(result: false),
      question: _question(),
      body: FlowBody(
        children: [
          if (rough != null && _showDates) ...[
            InfoNote(key: TravelDetailsScreen.infoKey, text: OutingStrings.roughDatesInfo(rough.months), tone: _tone),
            Gap.v(14),
          ],
          if (_showDates) ...[
            if (_stay)
              PillPickerField(
                key: TravelDetailsScreen.dateFieldKey,
                tone: _tone,
                label: OutingStrings.dates,
                requiredMark: true,
                value: _start == null ? null : TravelStrings.range(_start, _end),
                hint: OutingStrings.selectTravelDates,
                leadingArt: ListingArt.calendar,
                raised: true,
                onTap: _saving ? () {} : _pickRange,
              )
            else
              DateFieldPill(
                key: TravelDetailsScreen.dateFieldKey,
                tone: _tone,
                value: _start == null ? null : TravelStrings.range(_start, _end),
                hint: OutingStrings.selectTravelDates,
                onTap: _saving ? () {} : _pickRange,
              ),
            TipsTitle(TravelStrings.quickPicks),
            QuickPickChips(
              tone: _tone,
              picks: [for (final id in TravelQuickPicks.ids) QuickPick(id: id, label: TravelQuickPicks.label(id))],
              selectedId: TravelQuickPicks.matching(_start, _end, _today),
              onPick: _quick,
            ),
          ],
          if (_showPeople) ...[
            if (_stay)
              Padding(padding: DS.gapInsets(l: 2, t: 26, r: 2, b: 12), child: const FieldLabel(OutingStrings.whoIsGoing, requiredMark: true, first: true))
            else
              TipsTitle(OutingStrings.whoIsGoing),
            PeopleSteppers(
              stacked: _stay,
              tone: _tone,
              adults: _adults,
              children: _children,
              enabled: !_saving,
              onAdults: (v) => setState(() => _adults = v),
              onChildren: (v) => setState(() => _children = v),
            ),
          ],
        ],
      ),
      footer: FlowCta(label: OutingStrings.next, tone: _tone, loading: _saving, onNext: _canSave ? _save : null),
    );
  }
}
