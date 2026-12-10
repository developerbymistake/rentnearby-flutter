import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../controllers/outing_page_controller.dart';
import '../create/outing_draft.dart';
import '../controllers/outing_places_controller.dart';
import '../data/outing_repository.dart';
import '../models/outing_models.dart';
import '../models/outing_places.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_strings.dart';
import 'outing_places_list.dart';
import 'outing_remove_place_sheet.dart';

/// D2 manual days board (optional): day chips, the places of one day, a Move to menu per place, the rough-date note.
/// Days are 1..6 and, with exact dates, never more than the trip has.
class OutingDaysBoard extends StatefulWidget {
  const OutingDaysBoard({super.key, required this.tripId, this.when});

  final String tripId;
  final OutingWhen? when;

  static const Key chipsKey = ValueKey('days_chips');
  static const Key addDayKey = ValueKey('days_add_day');
  static const Key roughNoteKey = ValueKey('days_rough_note');
  static const Key addPlacesKey = ValueKey('days_add_places');
  static const Key emptyKey = ValueKey('days_empty');

  static Key chipKey(int day) => ValueKey('days_chip_$day');
  static Key menuKey(String spotId) => ValueKey('days_menu_$spotId');

  /// Most days the board allows: the exact trip length (nights + 1), never above 6.
  static int maxDaysFor(OutingWhen? w) {
    if (w is OutingExact) {
      final n = w.nights + 1;
      return n < 1 ? 1 : (n > OutingPlacesController.maxDays ? OutingPlacesController.maxDays : n);
    }
    return OutingPlacesController.maxDays;
  }

  static String dayLabel(OutingWhen? w, int day) =>
      w is OutingExact ? CreateFormats.day(DateTime(w.start.year, w.start.month, w.start.day + day - 1)) : OutingStrings.day(day);

  @override
  State<OutingDaysBoard> createState() => _OutingDaysBoardState();
}

class _OutingDaysBoardState extends State<OutingDaysBoard> {
  late final OutingPlacesController _c = OutingPlacesController.acquire(widget.tripId);
  OutingWhen? _when;
  int _day = 1;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _when = widget.when ?? OutingPageController.of(widget.tripId)?.card?.when;
    if (_when == null) unawaited(_findWhen());
    if (_c.state.value == PlacesLoad.idle) unawaited(_c.load());
  }

  Future<void> _findWhen() async {
    final p = await OutingRepository.instance.cachedPage(widget.tripId) ?? (await OutingRepository.instance.page(widget.tripId)).valueOrNull;
    if (mounted && p != null) setState(() => _when = p.card.when);
  }

  @override
  void dispose() {
    unawaited(OutingPlacesController.release(widget.tripId));
    super.dispose();
  }

  int get _max => OutingDaysBoard.maxDaysFor(_when);

  String _label(int day) => OutingDaysBoard.dayLabel(_when, day);

  int _days() {
    if (_when is OutingExact) return _max;
    final n = _c.dayCount > _shown ? _c.dayCount : _shown;
    return n > _max ? _max : n;
  }

  void _addDay() {
    final n = _days();
    if (n >= _max) return;
    setState(() {
      _shown = n + 1;
      _day = n + 1;
    });
  }

  Future<void> _menu(OutingPlace p, String choice) async {
    switch (choice) {
      case 'up':
        _c.moveInDay(p.spotId, -1, days: _max);
      case 'down':
        _c.moveInDay(p.spotId, 1, days: _max);
      case 'remove':
        final ok = await OutingRemovePlaceSheet.show(context, place: p, dayLabel: _label(_day));
        if (ok) _c.remove(p.spotId);
      default:
        final day = int.tryParse(choice);
        if (day != null) _c.moveToDay(p.spotId, day, days: _max);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.plan;
    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      resizeToAvoidBottomInset: false,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: OutingLook.pageGradient()),
        child: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FlowHeader(tone: tone, title: OutingStrings.days, large: true),
                  Expanded(child: Obx(() => _body(tone))),
                  PinnedFooter(
                    child: FlowCta(
                      key: OutingDaysBoard.addPlacesKey,
                      label: OutingStrings.addPlaces,
                      tone: tone,
                      onNext: () => OutingNav.openPlaces(widget.tripId, day: _day),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(ListingTone tone) {
    final items = _c.items.toList();
    if (items.isEmpty && _c.state.value == PlacesLoad.loading) {
      return Padding(
        padding: DS.gapInsets(l: 20, t: 20, r: 20),
        child: Column(children: [SkeletonBox(height: DS.s(72), borderRadius: DS.circular(18)), Gap.v(12), SkeletonBox(height: DS.s(72), borderRadius: DS.circular(18))]),
      );
    }
    if (items.isEmpty && _c.state.value == PlacesLoad.failed) {
      return Center(child: StateCard.error(title: _c.loadError ?? OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: () => _c.load(force: true)));
    }
    final days = _days();
    if (_day > days) _day = days;
    final ofDay = _c.ofDay(_day, days: _max);
    final rough = _when is! OutingExact;
    return ListView(
      padding: DS.gapInsets(b: 16),
      children: [
        Padding(
          padding: DS.gapInsets(l: 20, t: 14, r: 20, b: 12),
          // One line that scrolls sideways; the chips never wrap below.
          child: SingleChildScrollView(
            key: OutingDaysBoard.chipsKey,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(children: [
              for (var d = 1; d <= days; d++)
                Padding(
                  padding: EdgeInsets.only(right: DS.gh(8)),
                  child: ChoicePill(key: OutingDaysBoard.chipKey(d), tone: tone, fill: Colors.white, label: _label(d), selected: d == _day, onTap: () => setState(() => _day = d)),
                ),
              if (days < _max)
                Tap3D(
                  key: OutingDaysBoard.addDayKey,
                  onTap: _addDay,
                  label: OutingStrings.addDayRow,
                  child: Container(
                    constraints: BoxConstraints(minHeight: DS.s(ControlSizes.chip)),
                    padding: DS.sym(h: 16, v: 6),
                    decoration: BoxDecoration(borderRadius: DS.circular(18), border: Border.all(color: tone.g2.withValues(alpha: Alpha.scrim), width: DS.s(2))),
                    child: Center(
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text(OutingStrings.addDayRow, style: Ink3D.text(13.5, FontWeight.w700, tone.text, letterSpacing: 0)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
        if (rough)
          Padding(
            key: OutingDaysBoard.roughNoteKey,
            padding: DS.gapInsets(l: 20, r: 20, b: 12),
            child: InfoNote(text: OutingStrings.roughDaysNote, tone: tone),
          ),
        Padding(
          padding: DS.sym(h: 20),
          child: ofDay.isEmpty
              ? Padding(
                  key: OutingDaysBoard.emptyKey,
                  padding: DS.gapInsets(t: 30),
                  child: Text(OutingStrings.noPlacesLine, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
                )
              : OutingPlacesList(
                  places: ofDay,
                  tone: tone,
                  onReorder: (from, to) => _c.reorderInDay(_day, from, to, days: _max),
                  onReorderEnd: _c.flush,
                  menuFor: (p, i) => _PlaceMenu(
                    key: OutingDaysBoard.menuKey(p.spotId),
                    day: _day,
                    days: days,
                    labelFor: _label,
                    first: i == 0,
                    last: i == ofDay.length - 1,
                    onPick: (v) => _menu(p, v),
                  ),
                ),
        ),
      ],
    );
  }
}

/// Move to / Move up / Move down / Remove (mock `.pm` in D2).
class _PlaceMenu extends StatelessWidget {
  const _PlaceMenu({super.key, required this.day, required this.days, required this.labelFor, required this.first, required this.last, required this.onPick});

  final int day;
  final int days;
  final String Function(int day) labelFor;
  final bool first;
  final bool last;
  final ValueChanged<String> onPick;

  PopupMenuItem<String> _item(String value, IconData icon, String label, {bool danger = false}) => PopupMenuItem(
        value: value,
        height: DS.s(44),
        child: Row(
          children: [
            Icon(icon, size: DS.s(18), color: danger ? Form3D.error : Ink3D.title),
            Gap.h(12),
            Flexible(child: Text(label, style: Ink3D.text(15, FontWeight.w600, danger ? Form3D.error : Ink3D.title, letterSpacing: 0))),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: MaterialLocalizations.of(context).showMenuTooltip,
        padding: EdgeInsets.zero,
        icon: Icon(Icons.more_vert_rounded, size: DS.s(22), color: Ink3D.hint),
        color: DesignColors.surface,
        shape: RoundedRectangleBorder(borderRadius: DS.circular(18)),
        onSelected: onPick,
        itemBuilder: (_) => [
          for (var d = 1; d <= days; d++)
            if (d != day) _item('$d', Icons.arrow_forward_rounded, OutingStrings.moveTo(labelFor(d))),
          if (!first) _item('up', Icons.arrow_upward_rounded, OutingStrings.moveUp),
          if (!last) _item('down', Icons.arrow_downward_rounded, OutingStrings.moveDown),
          _item('remove', Icons.close_rounded, OutingStrings.remove, danger: true),
        ],
      );
}
