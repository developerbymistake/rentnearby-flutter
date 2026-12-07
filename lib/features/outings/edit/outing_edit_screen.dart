import 'dart:async';

import 'package:flutter/material.dart';

import '../outing_rules.dart';
import '../../../config/error_messages.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../trip/widgets/hub/hub_art.dart';
import '../controllers/outing_page_controller.dart';
import '../data/outing_errors.dart';
import '../data/outing_repository.dart';
import '../list/outing_format.dart';
import '../models/outing_models.dart';
import '../models/outing_requests.dart';
import '../outing_look.dart';
import '../outing_nav.dart';
import '../outing_strings.dart';
import '../page/outing_page_strings.dart';
import '../../rides/page/ride_page_strings.dart';
import '../../rides/ride_strings.dart';

/// D1 Edit plan / event / ride (a ride edits its start time as an event; meeting point and destination are locked): editable rows with a chevron (name, About, dates, how many), locked rows with a lock and a
/// toast (City, Who can join, Plan type; Place for an event). Save stays grey until something changed.
class OutingEditScreen extends StatefulWidget {
  const OutingEditScreen({super.key, required this.tripId, this.repository});

  final String tripId;
  final OutingRepository? repository;

  static const Key saveKey = ValueKey('outing_edit_save');
  static const Key nameKey = ValueKey('outing_edit_name');
  static const Key aboutKey = ValueKey('outing_edit_about');
  static const Key datesKey = ValueKey('outing_edit_dates');
  static const Key seatsKey = ValueKey('outing_edit_seats');
  static const Key cityKey = ValueKey('outing_edit_city');
  static const Key placeKey = ValueKey('outing_edit_place');
  static const Key meetKey = ValueKey('outing_edit_meet');
  static const Key whoKey = ValueKey('outing_edit_who');
  static const Key typeKey = ValueKey('outing_edit_type');
  static const Key seatsLineKey = ValueKey('outing_edit_seats_line');
  static const Key nameFieldKey = ValueKey('outing_edit_name_field');
  static const Key aboutFieldKey = ValueKey('outing_edit_about_field');
  static const Key sheetSaveKey = ValueKey('outing_edit_sheet_save');

  @override
  State<OutingEditScreen> createState() => _OutingEditScreenState();
}

class _OutingEditScreenState extends State<OutingEditScreen> {
  late final OutingRepository _repo = widget.repository ?? OutingRepository.instance;
  OutingPage? _page;
  bool _loading = true;
  OutingFailure? _loadFailure;
  bool _saving = false;
  String? _title;
  String? _about;
  int? _seats;
  DateTime? _eventAt;
  int? _belowJoined;

  bool get _changed => _title != null || _about != null || _seats != null || _eventAt != null;

  @override
  void initState() {
    super.initState();
    final p = OutingPageController.of(widget.tripId)?.page.value;
    if (p != null) {
      _page = p;
      _loading = false;
    }
    unawaited(_load(force: p != null));
  }

  Future<void> _load({bool force = false}) async {
    final r = await _repo.page(widget.tripId, force: force);
    if (!mounted) return;
    setState(() {
      _loading = false;
      switch (r) {
        case OutingOk<OutingPage>(:final value):
          _page = value;
          _loadFailure = null;
        case OutingErr<OutingPage>(:final failure):
          if (_page == null) _loadFailure = failure;
      }
    });
  }

  void _locked(String text) => AppToast.info(text);

  Future<void> _editName(OutingPage p) async {
    final v = await _TextSheet.show(context, tone: OutingLook.tone(p.card.kind), title: OutingStrings.nameRow(p.card.kind), initial: _title ?? p.card.title, maxLength: 60, fieldKey: OutingEditScreen.nameFieldKey);
    if (v == null || !mounted) return;
    setState(() => _title = v.trim() == p.card.title ? null : v.trim());
  }

  Future<void> _editAbout(OutingPage p) async {
    final v = await _TextSheet.show(context, tone: OutingLook.tone(p.card.kind), title: OutingStrings.about, initial: _about ?? p.about, maxLength: 500, multiline: true, fieldKey: OutingEditScreen.aboutFieldKey);
    if (v == null || !mounted) return;
    setState(() => _about = v.trim() == p.about.trim() ? null : v.trim());
  }

  Future<void> _editSeats(OutingPage p) async {
    final joined = p.card.goingCount - 1;
    final min = joined < 1 ? 1 : joined;
    final v = await _SeatsSheet.show(context, tone: OutingLook.tone(p.card.kind), initial: _seats ?? p.card.seats, min: min);
    if (v == null || !mounted) return;
    setState(() {
      _seats = v == p.card.seats ? null : v;
      _belowJoined = null;
    });
  }

  Future<void> _editDates(OutingPage p) async {
    final o = p.card;
    if (!o.isTimed) {
      await OutingNav.openTravelDetails(widget.tripId, TravelPurpose.edit);
      if (mounted) await _load(force: true);
      return;
    }
    final at = (_eventAt ?? (o.when is OutingAt ? (o.when as OutingAt).eventAt : DateTime.now())).toLocal();
    final today = OutingFormat.today();
    final day = await TemplateCalendarPopup.pickDate(context, initial: at, first: today, last: today.add(const Duration(days: 365)), label: OutingStrings.date);
    if (day == null || !mounted) return;
    final time = await TemplateTimePopup.pick(context, initial: TimeOfDay.fromDateTime(at), label: OutingStrings.time);
    if (time == null || !mounted) return;
    final next = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    setState(() => _eventAt = o.when is OutingAt && (o.when as OutingAt).eventAt.toLocal() == next ? null : next);
  }

  Future<void> _save() async {
    final p = _page;
    if (p == null || !_changed || _saving) return;
    setState(() => _saving = true);
    final r = await _repo.update(widget.tripId, UpdateOutingBody(version: p.version, title: _title, about: _about, seats: _seats, eventAt: _eventAt));
    if (!mounted) return;
    setState(() => _saving = false);
    switch (r) {
      case OutingOk<OutingPage>(:final value):
        OutingPageController.of(widget.tripId)?.page.value = value;
        AppToast.success(OutingStrings.saved);
        Navigator.of(context).maybePop();
      case OutingErr<OutingPage>(:final failure):
        switch (failure) {
          case OutingSeatsBelowJoined(:final joined):
            setState(() => _belowJoined = joined);
          case OutingVersionConflict():
            AppToast.info(OutingStrings.versionConflict(p.card.kind));
            setState(() {
              _title = _about = null;
              _seats = null;
              _eventAt = null;
            });
            await _load(force: true);
          case OutingLocked():
            AppToast.error(OutingStrings.lockedToast(p.card.kind));
          case OutingInvalidField(:final type) when type == OutingErrorTypes.textNotAllowed:
            AppToast.error(OutingStrings.textNotAllowed);
          case OutingOffline():
            AppToast.error(OutingStrings.offlineAction);
          default:
            ErrorMessages.show(failure, kind: p.card.kind, fallback: OutingStrings.failed);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _page;
    final tone = OutingLook.tone(p?.card.kind ?? OutingKind.plan);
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
                  FlowHeader(tone: tone, title: OutingStrings.editItem(p?.card.kind ?? OutingKind.plan), large: true),
                  Expanded(child: _body(p, tone)),
                  if (p != null)
                    PinnedFooter(
                      child: FlowCta(key: OutingEditScreen.saveKey, label: OutingStrings.save, tone: tone, loading: _saving, onNext: _changed ? _save : null),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(OutingPage? p, ListingTone tone) {
    if (p == null) {
      if (_loading) {
        return ListView(
          padding: DS.gapInsets(l: 20, t: 20, r: 20),
          physics: const NeverScrollableScrollPhysics(),
          children: [for (var i = 0; i < 5; i++) Padding(padding: DS.gapInsets(b: 10), child: SkeletonBox(height: DS.s(66), borderRadius: DS.circular(18)))],
        );
      }
      return Center(
        child: StateCard.error(
          title: _loadFailure is OutingOffline ? OutingStrings.offlineAction : OutingStrings.failed,
          actionLabel: OutingStrings.retry,
          onAction: () {
            setState(() => _loading = true);
            _load(force: true);
          },
        ),
      );
    }
    final o = p.card;
    final k = o.kind;
    final seats = _seats ?? o.seats;
    final when = o.isTimed && _eventAt != null ? OutingFormat.when(OutingAt(_eventAt!)) : OutingFormat.when(o.when);
    final below = _belowJoined;
    return ListView(
      padding: DS.gapInsets(l: 20, t: 10, r: 20, b: 16),
      children: [
        _EditRow(key: OutingEditScreen.nameKey, art: ListingArt.flag, label: OutingStrings.nameRow(k), value: _title ?? o.title, tone: tone, onTap: () => _editName(p)),
        _EditRow(key: OutingEditScreen.aboutKey, art: ListingArt.memo, label: OutingStrings.about, value: _about ?? p.about, tone: tone, onTap: () => _editAbout(p)),
        _EditRow(key: OutingEditScreen.datesKey, art: ListingArt.calendar, label: OutingStrings.dates, value: when, tone: tone, onTap: () => _editDates(p)),
        _EditRow(key: OutingEditScreen.seatsKey, art: HubArt.buddies, label: OutingStrings.seatsRow, value: '$seats ${OutingStrings.people.toLowerCase()}', tone: tone, onTap: () => _editSeats(p)),
        if (below != null)
          Padding(
            key: OutingEditScreen.seatsLineKey,
            padding: DS.gapInsets(l: 6, t: 0, r: 6, b: 10),
            child: Text(OutingStrings.seatsBelowJoined(below), style: Ink3D.text(13, FontWeight.w600, Form3D.error, letterSpacing: 0)),
          ),
        if (o.isRide) ...[
          _EditRow(key: OutingEditScreen.meetKey, art: ListingArt.roundPushpin, label: RideStrings.meetTitle, value: p.meet?.name ?? o.meetName ?? '', tone: tone, locked: true, onTap: () => _locked(RidePageStrings.meetLocked)),
          _EditRow(key: OutingEditScreen.cityKey, art: ListingArt.flag, label: RideStrings.destinationTitle, value: o.cityLine, tone: tone, locked: true, onTap: () => _locked(RidePageStrings.destinationLocked)),
        ] else if (o.isEvent)
          _EditRow(key: OutingEditScreen.placeKey, art: ListingArt.roundPushpin, label: OutingPageStrings.place, value: p.place?.name ?? o.placeName ?? o.city.name, tone: tone, locked: true, onTap: () => _locked(OutingStrings.placeLocked))
        else
          _EditRow(key: OutingEditScreen.cityKey, art: ListingArt.roundPushpin, label: OutingStrings.city, value: o.city.name, tone: tone, locked: true, onTap: () => _locked(OutingStrings.cityLocked(k))),
        _EditRow(key: OutingEditScreen.whoKey, art: ListingArt.shield, label: OutingStrings.whoRow, value: _whoValue(o.joinGender), tone: tone, locked: true, onTap: () => _locked(OutingStrings.whoLocked(k))),
        _EditRow(key: OutingEditScreen.typeKey, art: ListingArt.locked, label: OutingStrings.typeRow(k), value: OutingStrings.visibilityTag(o.visibility), tone: tone, locked: true, onTap: () => _locked(OutingStrings.typeLocked(k))),
      ],
    );
  }

  static String _whoValue(JoinGender g) => switch (g) {
        JoinGender.anyone => OutingStrings.anyone,
        JoinGender.men => OutingStrings.men,
        JoinGender.women => OutingStrings.women,
      };
}

/// One row (mock `.lkr`) on the existing IconRow3D: small label, value, chevron or lock.
class _EditRow extends StatelessWidget {
  const _EditRow({super.key, required this.art, required this.label, required this.value, required this.tone, required this.onTap, this.locked = false});

  final String art;
  final String label;
  final String value;
  final ListingTone tone;
  final VoidCallback onTap;
  final bool locked;

  static final RegExp _space = RegExp(r'\s+');

  @override
  Widget build(BuildContext context) => Container(
        margin: DS.gapInsets(b: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18), boxShadow: FlowLook.input()),
        child: Semantics(
          button: true,
          label: '$label, $value${locked ? ', ${OutingPageStrings.locked}' : ''}',
          excludeSemantics: true,
          child: IconRow3D(
            art: art,
            tile: 40,
            tone: tone,
            title: label,
            titleStyle: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0),
            subtitleChild: Text(value.trim().replaceAll(_space, ' '), maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            trailing: Icon(locked ? Icons.lock_rounded : Icons.chevron_right_rounded, size: DS.s(locked ? 18 : 22), color: Ink3D.hint),
            onTap: onTap,
          ),
        ),
      );
}

/// Name / About sheet: a text field on Sheet3D (fixed height with the keyboard), Save pinned at the bottom; sized like
/// the Edit profile name / About sheets.
class _TextSheet extends StatefulWidget {
  const _TextSheet({required this.tone, required this.title, required this.initial, required this.maxLength, required this.multiline, required this.fieldKey});

  final ListingTone tone;
  final String title;
  final String initial;
  final int maxLength;
  final bool multiline;
  final Key fieldKey;

  static Future<String?> show(
    BuildContext context, {
    required ListingTone tone,
    required String title,
    required String initial,
    required int maxLength,
    required Key fieldKey,
    bool multiline = false,
  }) =>
      Sheet3D.show<String>(
        context,
        builder: (_) => _TextSheet(tone: tone, title: title, initial: initial, maxLength: maxLength, multiline: multiline, fieldKey: fieldKey),
      );

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Sheet3D(
        tone: widget.tone,
        title: widget.title,
        size: widget.multiline ? SheetSize.confirm : SheetSize.short,
        footer: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _text,
          builder: (context, v, _) => GradientPillButton(
            key: OutingEditScreen.sheetSaveKey,
            tone: widget.tone,
            label: OutingStrings.save,
            height: 56,
            enabled: v.text.trim().isNotEmpty,
            offColor: DesignColors.progressTrack,
            offLabelColor: Form3D.todoText,
            onTap: () => Navigator.of(context).pop(v.text),
          ),
        ),
        child: BigInputField(
          fieldKey: widget.fieldKey,
          controller: _text,
          tone: widget.tone,
          maxLength: widget.maxLength,
          multiline: widget.multiline,
          autofocus: true,
          action: widget.multiline ? TextInputAction.newline : TextInputAction.done,
        ),
      );
}

/// How many can join: the create flow's slider in a sheet; never below the people already in.
class _SeatsSheet extends StatefulWidget {
  const _SeatsSheet({required this.tone, required this.initial, required this.min});

  final ListingTone tone;
  final int initial;
  final int min;

  static Future<int?> show(BuildContext context, {required ListingTone tone, required int initial, required int min}) =>
      Sheet3D.show<int>(context, builder: (_) => _SeatsSheet(tone: tone, initial: initial, min: min));

  @override
  State<_SeatsSheet> createState() => _SeatsSheetState();
}

class _SeatsSheetState extends State<_SeatsSheet> {
  late int _value = widget.initial < widget.min ? widget.min : widget.initial;

  @override
  Widget build(BuildContext context) => Sheet3D(
        tone: widget.tone,
        title: OutingStrings.seatsTitle,
        size: SheetSize.form,
        footer: GradientPillButton(tone: widget.tone, label: OutingStrings.save, height: 56, onTap: () => Navigator.of(context).pop(_value)),
        child: GlossyCountSlider(
          value: _value,
          min: widget.min,
          max: OutingRules.seatsMax,
          tone: widget.tone,
          unitLabel: OutingStrings.people,
          onChanged: (_) {},
          onChangeEnd: (v) => _value = v,
        ),
      );
}
