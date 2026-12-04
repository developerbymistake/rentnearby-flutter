import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../explore/explore_nav.dart';
import '../../explore/models/explore_models.dart';
import '../../explore/search/refine_plans_sheet.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/outing_look.dart';
import '../../plan_limits/item_limit_strings.dart';
import '../../plan_limits/plus_gate.dart';
import '../../social/shared/social_me_controller.dart';
import '../people_strings.dart';
import 'people_filters.dart';

/// S10 Refine Search on People: Location and Date for everybody, Advanced Filters live with `peopleSearch`,
/// blurred with Get Plus without it (a tap on the area opens the Plus sheet). No text field; fixed footer (Apply Filters, Reset).
class RefinePeopleSheet extends StatefulWidget {
  const RefinePeopleSheet({
    super.key,
    required this.city,
    this.range,
    this.filters = PeopleFilters.none,
    required this.anyTimeLabel,
    required this.onPickLocation,
    required this.onPickDates,
    this.hasEventCity,
    this.switchOn,
  });

  final ExploreCityArg city;
  final DateTimeRange? range;
  final PeopleFilters filters;

  /// The empty Date row text (the search page's "Any time").
  final String anyTimeLabel;

  /// Opens the place page; null = keep the city.
  final Future<ExploreCityArg?> Function() onPickLocation;

  /// Opens the range calendar with the current range; null = keep the dates.
  final Future<DateTimeRange?> Function(DateTimeRange? current) onPickDates;

  /// Null = the viewer's server event city is known (`/social/me.eventCity`).
  final bool? hasEventCity;

  /// Tests; null = `itemLimits.peopleSearch`, live while the sheet is open.
  final bool? switchOn;

  static const Key locationKey = ValueKey('refine_people_location');
  static const Key dateKey = ValueKey('refine_people_date');
  static const Key clearDatesKey = ValueKey('refine_people_clear_dates');
  static const Key advancedKey = ValueKey('refine_people_advanced');
  static const Key lockedKey = ValueKey('refine_people_locked');
  static const Key getPlusKey = ValueKey('refine_people_get_plus');
  static const Key applyKey = ValueKey('refine_people_apply');
  static const Key resetKey = ValueKey('refine_people_reset');
  static const Key ageKey = ValueKey('refine_people_age');
  static Key sortKey(PeopleSort s) => ValueKey('refine_people_sort_${s.wire}');
  static Key activeKey(PeopleActive a) => ValueKey('refine_people_active_${a.wire}');
  static Key genderKey(PeopleGender? g) => ValueKey('refine_people_gender_${g?.wire ?? 'all'}');

  static Future<RefinePeopleResult?> show(
    BuildContext context, {
    required ExploreCityArg city,
    DateTimeRange? range,
    PeopleFilters filters = PeopleFilters.none,
    required String anyTimeLabel,
    required Future<ExploreCityArg?> Function() onPickLocation,
    required Future<DateTimeRange?> Function(DateTimeRange? current) onPickDates,
    bool? hasEventCity,
  }) =>
      Sheet3D.show<RefinePeopleResult>(
        context,
        builder: (_) => RefinePeopleSheet(
          city: city,
          range: range,
          filters: filters,
          anyTimeLabel: anyTimeLabel,
          onPickLocation: onPickLocation,
          onPickDates: onPickDates,
          hasEventCity: hasEventCity,
        ),
      );

  @override
  State<RefinePeopleSheet> createState() => _RefinePeopleSheetState();
}

class _RefinePeopleSheetState extends State<RefinePeopleSheet> {
  late ExploreCityArg _city = widget.city;
  late DateTimeRange? _range = widget.range;
  late PeopleFilters _filters = widget.filters;

  ListingTone get _tone => OutingLook.plan;

  bool get _hasEventCity => widget.hasEventCity ?? SocialMeController.maybe?.eventCity != null;

  static TextStyle get _label => RefineFieldRow.labelStyle;
  static TextStyle get _heading => Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0);

  Future<void> _pickLocation() async {
    final c = await widget.onPickLocation();
    if (c != null && mounted) setState(() => _city = c);
  }

  Future<void> _pickDates() async {
    final r = await widget.onPickDates(_range);
    if (r != null && mounted) setState(() => _range = r);
  }

  void _reset() => setState(() {
        _range = null;
        _filters = PeopleFilters.none;
      });

  void _apply(bool on) => Navigator.of(context).pop(RefinePeopleResult(city: _city, range: _range, filters: on ? _filters : PeopleFilters.none));

  @override
  Widget build(BuildContext context) {
    final given = widget.switchOn;
    if (given != null) return _sheet(given);
    final me = SocialMeController.maybe;
    if (me == null) return _sheet(false);
    return Obx(() => _sheet(me.itemLimits.peopleSearch));
  }

  Widget _sheet(bool on) {
    final r = _range;
    return Sheet3D(
      tone: _tone,
      title: PeopleStrings.refineSearch,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GradientPillButton(key: RefinePeopleSheet.applyKey, tone: _tone, label: PeopleStrings.applyFilters, onTap: () => _apply(on)),
          Gap.v(6),
          Center(
            child: Tap3D(
              tapKey: RefinePeopleSheet.resetKey,
              onTap: _reset,
              label: PeopleStrings.reset,
              exclude: true,
              child: Padding(
                padding: DS.sym(h: 16, v: 8),
                child: Text(PeopleStrings.reset, style: Ink3D.text(14, FontWeight.w700, _tone.text, letterSpacing: 0)),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(PeopleStrings.location, style: _label),
          RefineFieldRow(
            key: RefinePeopleSheet.locationKey,
            art: ListingArt.roundPushpin,
            text: _city.name,
            semantics: '${PeopleStrings.location}, ${_city.name}',
            onTap: _pickLocation,
          ),
          Text(PeopleStrings.date, style: _label),
          RefineFieldRow(
            key: RefinePeopleSheet.dateKey,
            clearKey: RefinePeopleSheet.clearDatesKey,
            art: ListingArt.calendar,
            text: r == null ? widget.anyTimeLabel : OutingFormat.range(r.start, r.end),
            semantics: '${PeopleStrings.date}, ${r == null ? widget.anyTimeLabel : OutingFormat.range(r.start, r.end)}',
            onTap: _pickDates,
            onClear: r == null ? null : () => setState(() => _range = null),
          ),
          Gap.v(4),
          Row(children: [
            Flexible(child: Text(PeopleStrings.advancedFilters, style: _heading)),
            if (!on) ...[Gap.h(6), Icon(Icons.lock_rounded, size: DS.s(15), color: Ink3D.sub)],
          ]),
          Gap.v(8),
          if (on) KeyedSubtree(key: RefinePeopleSheet.advancedKey, child: _advanced(live: true)) else _locked(),
        ],
      ),
    );
  }

  void _openPlus() => PlusGate.show(context, PlusFeatures.peopleSearch);

  Widget _locked() => GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _openPlus,
        child: Stack(
          key: RefinePeopleSheet.lockedKey,
          children: [
            ExcludeSemantics(
              child: IgnorePointer(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: DS.s(5), sigmaY: DS.s(5)),
                  child: Opacity(opacity: Alpha.v30, child: _advanced(live: false)),
                ),
              ),
            ),
            Positioned.fill(
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    width: DS.s(290),
                    padding: DS.sym(h: 14, v: 14),
                    decoration: BoxDecoration(color: DesignColors.surface.withValues(alpha: Alpha.v95), borderRadius: DS.circular(24), boxShadow: ApprovedShadows.white),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: DS.s(38),
                          height: DS.s(38),
                          decoration: const BoxDecoration(color: DesignColors.brandNavy, shape: BoxShape.circle),
                          child: Icon(Icons.lock_rounded, size: DS.s(20), color: DesignColors.onPrimary),
                        ),
                        Gap.v(8),
                        Text(PeopleStrings.unlockFilters, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: _heading),
                        Text(PeopleStrings.unlockFiltersLine, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: _label),
                        Gap.v(10),
                        GradientPillButton(
                          key: RefinePeopleSheet.getPlusKey,
                          tone: _tone,
                          label: ItemLimitStrings.getPlus,
                          height: 44,
                          expand: false,
                          onTap: _openPlus,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _advanced({required bool live}) {
    final f = _filters;
    final nearest = live && _hasEventCity;
    // Taps can land before the next frame: each change reads _filters at tap time, never the build-time copy.
    void set(PeopleFilters Function(PeopleFilters now) change) => setState(() => _filters = change(_filters));
    Widget pills(List<ChoicePill> children) => Padding(
          padding: DS.gapInsets(t: 6, b: 12),
          child: RefineChips(children: children),
        );
    final ages = f.ageValues;
    final ageText = '${ages.start.round()} - ${f.ageMax == null ? PeopleStrings.agePlus : ages.end.round()}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(PeopleStrings.sortBy, style: _label),
        pills([
          ChoicePill(
            key: RefinePeopleSheet.sortKey(PeopleSort.active),
            tone: _tone,
            label: PeopleStrings.lastActive,
            selected: f.sort == PeopleSort.active,
            onTap: live ? () => set((n) => n.withSort(PeopleSort.active)) : null,
          ),
          ChoicePill(
            key: RefinePeopleSheet.sortKey(PeopleSort.distance),
            tone: _tone,
            label: PeopleStrings.nearestFirst,
            selected: f.sort == PeopleSort.distance,
            enabled: nearest,
            onTap: nearest ? () => set((n) => n.withSort(PeopleSort.distance)) : null,
          ),
        ]),
        Text(PeopleStrings.lastActive, style: _label),
        pills([
          for (final (a, label) in [
            (PeopleActive.today, PeopleStrings.today),
            (PeopleActive.week, PeopleStrings.last7Days),
            (PeopleActive.month, PeopleStrings.thisMonth),
          ])
            ChoicePill(
              key: RefinePeopleSheet.activeKey(a),
              tone: _tone,
              label: label,
              selected: f.active == a,
              onTap: live ? () => set((n) => n.withActive(n.active == a ? null : a)) : null,
            ),
        ]),
        Text(PeopleStrings.gender, style: _label),
        pills([
          for (final (g, label) in <(PeopleGender?, String)>[
            (null, PeopleStrings.all),
            (PeopleGender.male, PeopleStrings.male),
            (PeopleGender.female, PeopleStrings.female),
          ])
            ChoicePill(
              key: RefinePeopleSheet.genderKey(g),
              tone: _tone,
              label: label,
              selected: f.gender == g,
              onTap: live ? () => set((n) => n.withGender(g)) : null,
            ),
        ]),
        Row(children: [
          Expanded(child: Text(PeopleStrings.age, style: _label)),
          Text(ageText, style: Ink3D.text(13, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
        ]),
        SliderTheme(
          data: ringSliderTheme(context, color: _tone.g2),
          child: RangeSlider(
            key: RefinePeopleSheet.ageKey,
            values: ages,
            min: PeopleFilters.ageFloor.toDouble(),
            max: PeopleFilters.ageTop.toDouble(),
            divisions: PeopleFilters.ageTop - PeopleFilters.ageFloor,
            onChanged: live ? (v) => set((n) => n.withAges(v.start.round(), v.end.round())) : null,
          ),
        ),
      ],
    );
  }
}
