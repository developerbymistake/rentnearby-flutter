import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/outing_look.dart';
import '../../people/people_strings.dart';
import '../explore_nav.dart';
import 'explore_search_controller.dart';
import 'search_strings.dart';

/// What Apply returns: the place, the dates (null = Any time) and the join rule.
class RefinePlansResult {
  const RefinePlansResult({required this.city, this.range, this.who = PlanWho.everyone});

  final ExploreCityArg city;
  final DateTimeRange? range;
  final PlanWho who;
}

/// S11 Refine Search on Plans (`AppSheet.show` through `Sheet3D.show`, fixed footer, no text field): Location, Date (x clears),
/// Gender Preference chips (Everyone preselected), Apply Filters, Reset. No Plus lock.
class RefinePlansSheet extends StatefulWidget {
  const RefinePlansSheet({
    super.key,
    required this.city,
    this.range,
    this.who = PlanWho.everyone,
    required this.onPickLocation,
    required this.onPickDates,
  });

  final ExploreCityArg city;
  final DateTimeRange? range;
  final PlanWho who;

  /// Opens the place page; null = keep the city.
  final Future<ExploreCityArg?> Function() onPickLocation;

  /// Opens the range calendar with the current range; null = keep the dates.
  final Future<DateTimeRange?> Function(DateTimeRange? current) onPickDates;

  static const Key locationKey = ValueKey('refine_plans_location');
  static const Key dateKey = ValueKey('refine_plans_date');
  static const Key clearDatesKey = ValueKey('refine_plans_clear_dates');
  static const Key applyKey = ValueKey('refine_plans_apply');
  static const Key resetKey = ValueKey('refine_plans_reset');

  static Key chipKey(PlanWho w) => ValueKey('refine_plans_${w.name}');

  static String labelOf(PlanWho w) => switch (w) {
        PlanWho.everyone => SearchStrings.everyone,
        PlanWho.men => SearchStrings.menOnly,
        PlanWho.women => SearchStrings.womenOnly,
      };

  static Future<RefinePlansResult?> show(
    BuildContext context, {
    required ExploreCityArg city,
    DateTimeRange? range,
    PlanWho who = PlanWho.everyone,
    required Future<ExploreCityArg?> Function() onPickLocation,
    required Future<DateTimeRange?> Function(DateTimeRange? current) onPickDates,
  }) =>
      Sheet3D.show<RefinePlansResult>(
        context,
        builder: (_) => RefinePlansSheet(city: city, range: range, who: who, onPickLocation: onPickLocation, onPickDates: onPickDates),
      );

  @override
  State<RefinePlansSheet> createState() => _RefinePlansSheetState();
}

class _RefinePlansSheetState extends State<RefinePlansSheet> {
  late ExploreCityArg _city = widget.city;
  late DateTimeRange? _range = widget.range;
  late PlanWho _who = widget.who;

  ListingTone get _tone => OutingLook.plan;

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
        _who = PlanWho.everyone;
      });

  void _apply() => Navigator.of(context).pop(RefinePlansResult(city: _city, range: _range, who: _who));

  @override
  Widget build(BuildContext context) {
    final r = _range;
    final dates = r == null ? SearchStrings.anyTime : OutingFormat.range(r.start, r.end);
    return Sheet3D(
      tone: _tone,
      title: PeopleStrings.refineSearch,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GradientPillButton(key: RefinePlansSheet.applyKey, tone: _tone, label: PeopleStrings.applyFilters, onTap: _apply),
          Gap.v(6),
          Center(
            child: Tap3D(
              tapKey: RefinePlansSheet.resetKey,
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
          Text(PeopleStrings.location, style: RefineFieldRow.labelStyle),
          RefineFieldRow(
            key: RefinePlansSheet.locationKey,
            art: ListingArt.roundPushpin,
            text: _city.name,
            semantics: '${PeopleStrings.location}, ${_city.name}',
            onTap: _pickLocation,
          ),
          Text(PeopleStrings.date, style: RefineFieldRow.labelStyle),
          RefineFieldRow(
            key: RefinePlansSheet.dateKey,
            art: ListingArt.calendar,
            text: dates,
            semantics: '${PeopleStrings.date}, $dates',
            onTap: _pickDates,
            clearKey: RefinePlansSheet.clearDatesKey,
            onClear: r == null ? null : () => setState(() => _range = null),
          ),
          Text(SearchStrings.genderPreference, style: RefineFieldRow.labelStyle),
          Gap.v(8),
          RefineChips(
            children: [
              for (final w in PlanWho.values)
                ChoicePill(key: RefinePlansSheet.chipKey(w), tone: _tone, label: RefinePlansSheet.labelOf(w), selected: w == _who, onTap: () => setState(() => _who = w)),
            ],
          ),
          Gap.v(14),
        ],
      ),
    );
  }
}

/// Mock `.rl` + `.rff`: the grey field row of the Refine sheets (art, one line, chevron; with [onClear] an x instead).
class RefineFieldRow extends StatelessWidget {
  const RefineFieldRow({super.key, required this.art, required this.text, required this.semantics, required this.onTap, this.onClear, this.clearKey});

  final String art;
  final String text;
  final String semantics;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final Key? clearKey;

  static TextStyle get labelStyle => Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0);
  static TextStyle get valueStyle => Ink3D.text(14, FontWeight.w400, Ink3D.title, letterSpacing: 0);

  @override
  Widget build(BuildContext context) {
    final clear = onClear;
    return Padding(
      padding: DS.gapInsets(t: 6, b: 12),
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(48)),
        decoration: BoxDecoration(color: DesignColors.brandTint, borderRadius: DS.circular(16)),
        child: Row(
          children: [
            Expanded(
              child: Tap3D(
                onTap: onTap,
                label: semantics,
                exclude: true,
                child: Padding(
                  padding: DS.insets(l: 14, t: 10, r: 6, b: 10),
                  child: Row(children: [
                    ExcludeSemantics(child: Image.asset(art, width: DS.s(22), height: DS.s(22))),
                    Gap.h(10),
                    Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: valueStyle)),
                    if (clear == null) Icon(Icons.chevron_right_rounded, size: DS.s(20), color: Ink3D.grey),
                  ]),
                ),
              ),
            ),
            if (clear != null)
              Tap3D(
                tapKey: clearKey,
                onTap: clear,
                label: SearchStrings.clearDates,
                child: Padding(padding: DS.insets(l: 8, t: 10, r: 14, b: 10), child: Icon(Icons.close_rounded, size: DS.s(18), color: Ink3D.grey)),
              ),
          ],
        ),
      ),
    );
  }
}

/// One row of equal-width chips; when a label would be cut (narrow phone, large text) the chips wrap instead.
class RefineChips extends StatelessWidget {
  const RefineChips({super.key, required this.children});

  final List<ChoicePill> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final gap = DS.gh(8);
        final cell = (box.maxWidth - gap * (children.length - 1)) / children.length;
        final style = DefaultTextStyle.of(context).style.merge(Ink3D.text(13, FontWeight.w600, Ink3D.title, letterSpacing: 0));
        final scaler = MediaQuery.textScalerOf(context);
        final pad = DS.sym(h: 14).horizontal + 3;
        var fits = true;
        for (final pill in children) {
          final p = TextPainter(text: TextSpan(text: pill.label, style: style), maxLines: 1, textDirection: TextDirection.ltr, textScaler: scaler)..layout();
          if (p.width + pad > cell) fits = false;
          p.dispose();
        }
        if (!fits) return Wrap(spacing: gap, runSpacing: DS.gv(8), children: children);
        return Row(children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(width: gap), Expanded(child: children[i])],
        ]);
      });
}
