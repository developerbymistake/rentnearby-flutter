import 'package:flutter/material.dart';
import '../tokens/design_colors.dart';
import '../tokens/listing_palette.dart';
import '../tokens/type_tokens.dart';
import 'art_3d.dart';
import 'dialog_3d.dart';
import 'kit_tone.dart';
import 'motion_kit.dart';
import 'pill_buttons_3d.dart';
import 'state_card.dart';
import 'package:bakhli/design/tokens/design_scale.dart';

const List<String> _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const List<String> _monthsShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const List<String> _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String kitDayLabel(DateTime d) =>
    '${_days[d.weekday - 1]}, ${d.day.toString().padLeft(2, '0')} ${_monthsShort[d.month - 1]}';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
bool _same(DateTime? a, DateTime? b) =>
    a != null &&
    b != null &&
    a.year == b.year &&
    a.month == b.month &&
    a.day == b.day;

class TemplateCalendarPopup extends StatefulWidget {
  const TemplateCalendarPopup({
    super.key,
    this.initialStartDate,
    this.initialEndDate,
    this.minimumDate,
    this.maximumDate,
    this.singleDate = false,
    this.tone = KitTone.brand,
    this.fromLabel = 'From',
    this.toLabel = 'To',
    this.applyLabel = 'Apply',
    this.barrierDismissible = true,
    this.onApply,
    this.art,
  });

  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final DateTime? minimumDate;
  final DateTime? maximumDate;
  final bool singleDate;
  final KitTone tone;
  final String fromLabel;
  final String toLabel;
  final String applyLabel;
  final bool barrierDismissible;
  final void Function(DateTime start, DateTime end)? onApply;
  final String? art;

  static Future<DateTime?> pickDate(
    BuildContext context, {
    DateTime? initial,
    DateTime? first,
    DateTime? last,
    String label = 'Date',
    KitTone tone = KitTone.brand,
    bool useRootNavigator = true,
    String? art,
  }) {
    DateTime? result;
    return showDialog<DateTime>(
      context: context,
      useRootNavigator: useRootNavigator,
      barrierColor: DesignColors.scrim,
      builder: (ctx) => TemplateCalendarPopup(
        singleDate: true,
        initialStartDate: initial,
        minimumDate: first,
        maximumDate: last,
        fromLabel: label,
        tone: tone,
        art: art,
        onApply: (s, _) => result = s,
      ),
    ).then((_) => result);
  }

  static Future<DateTimeRange?> pickRange(
    BuildContext context, {
    DateTime? initialStart,
    DateTime? initialEnd,
    DateTime? first,
    DateTime? last,
    KitTone tone = KitTone.brand,
    bool useRootNavigator = true,
  }) {
    DateTimeRange? result;
    return showDialog<DateTimeRange>(
      context: context,
      useRootNavigator: useRootNavigator,
      barrierColor: DesignColors.scrim,
      builder: (ctx) => TemplateCalendarPopup(
        initialStartDate: initialStart,
        initialEndDate: initialEnd,
        minimumDate: first,
        maximumDate: last,
        tone: tone,
        onApply: (s, e) => result = DateTimeRange(start: s, end: e),
      ),
    ).then((_) => result);
  }

  @override
  State<TemplateCalendarPopup> createState() => _TemplateCalendarPopupState();
}

class _TemplateCalendarPopupState extends State<TemplateCalendarPopup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
  );
  DateTime? _start;
  DateTime? _end;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _start = widget.initialStartDate == null
        ? null
        : _day(widget.initialStartDate!);
    _end = widget.singleDate
        ? _start
        : (widget.initialEndDate == null ? null : _day(widget.initialEndDate!));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (KitMotion.reduce(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  bool get _ready => _start != null && _end != null;

  void _apply() {
    if (!_ready) return;
    widget.onApply?.call(_start!, _end!);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _c, curve: Curves.fastOutSlowIn);
    final tone = listingToneOf(widget.tone);
    final single = widget.singleDate;
    String d(DateTime? v) => v == null ? '--/--' : kitDayLabel(v);
    return FadeTransition(
      opacity: fade,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.94, end: 1).animate(fade),
        child: Dialog3D(
          tone: tone,
          art: widget.art ?? ListingArt.calendar,
          label: single ? widget.fromLabel : '${widget.fromLabel} - ${widget.toLabel}',
          title: single ? d(_start) : '${d(_start)} - ${d(_end)}',
          content: _CalendarGrid(
            start: _start,
            end: _end,
            min: widget.minimumDate == null ? null : _day(widget.minimumDate!),
            max: widget.maximumDate == null ? null : _day(widget.maximumDate!),
            single: single,
            tone: tone,
            onChange: (s, e) => setState(() {
              _start = s;
              _end = e;
            }),
          ),
          primaryLabel: widget.applyLabel,
          primaryEnabled: _ready,
          onPrimary: _ready ? _apply : null,
        ),
      ),
    );
  }
}

class TemplateCalendarGrid extends StatelessWidget {
  const TemplateCalendarGrid({
    super.key,
    required this.start,
    required this.onChange,
    this.end,
    this.min,
    this.max,
    this.single = true,
    this.tone,
    this.allowJump = true,
    this.stacked = false,
    this.today,
  });

  /// The ringed day; null = the device date.
  final DateTime? today;

  final DateTime? start;
  final DateTime? end;
  final DateTime? min;
  final DateTime? max;
  final bool single;
  final ListingTone? tone;
  final bool allowJump;

  /// Months [min]..[max] in one lazy vertical list under one weekday row (search S5a-c); needs a bounded height.
  final bool stacked;
  final void Function(DateTime? start, DateTime? end) onChange;

  static Key monthKey(int year, int month) => ValueKey('cal_month_${year}_$month');

  @override
  Widget build(BuildContext context) {
    final s = start == null ? null : _day(start!);
    if (stacked) {
      return _StackedCalendar(
        rules: _RangeRules(
          start: s,
          end: single ? s : (end == null ? null : _day(end!)),
          min: min == null ? null : _day(min!),
          max: max == null ? null : _day(max!),
          single: single,
          onChange: onChange,
        ),
        tone: tone ?? listingToneOf(KitTone.brand),
        today: today,
      );
    }
    return _CalendarGrid(
      today: today,
      start: s,
      end: single ? s : (end == null ? null : _day(end!)),
      min: min == null ? null : _day(min!),
      max: max == null ? null : _day(max!),
      single: single,
      tone: tone ?? listingToneOf(KitTone.brand),
      onChange: onChange,
      allowJump: allowJump,
    );
  }
}

class _CalendarGrid extends StatefulWidget {
  const _CalendarGrid({
    required this.start,
    required this.end,
    required this.min,
    required this.max,
    required this.single,
    required this.tone,
    required this.onChange,
    this.allowJump = true,
    this.today,
  });

  final bool allowJump;
  final DateTime? today;

  final DateTime? start;
  final DateTime? end;
  final DateTime? min;
  final DateTime? max;
  final bool single;
  final ListingTone tone;
  final void Function(DateTime? start, DateTime? end) onChange;

  @override
  State<_CalendarGrid> createState() => _CalendarGridState();
}

class _CalendarGridState extends State<_CalendarGrid> {
  late DateTime _month = _initialMonth();

  DateTime _initialMonth() {
    var d = widget.start ?? widget.min ?? DateTime.now();
    if (widget.start == null && widget.max != null && d.isAfter(widget.max!)) d = widget.max!;
    return DateTime(d.year, d.month);
  }

  int _pickStage = 0;
  int? _pickYear;

  int get _firstYear => widget.min?.year ?? DateTime.now().year - 100;
  int get _lastYear => widget.max?.year ?? DateTime.now().year + 10;

  bool _monthAllowed(int y, int m) =>
      (widget.min == null ||
          !DateTime(
            y,
            m + 1,
          ).isBefore(DateTime(widget.min!.year, widget.min!.month))) &&
      (widget.max == null ||
          !DateTime(
            y,
            m,
          ).isAfter(DateTime(widget.max!.year, widget.max!.month)));

  Widget _jumpGrid(Color accent) {
    final years = _pickStage == 1;
    final items = years
        ? [for (var y = _lastYear; y >= _firstYear; y--) y]
        : [for (var m = 0; m < 12; m++) m];
    return SizedBox(
      height: DS.s(300),
      child: GridView.builder(
        padding: EdgeInsets.fromLTRB(DS.s(12), DS.s(4), DS.s(12), DS.s(8)),
        physics: const BouncingScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisExtent: DS.s(52),
          mainAxisSpacing: DS.gv(8),
          crossAxisSpacing: DS.gh(8),
        ),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final v = items[i];
          final on = years
              ? v == _month.year
              : (_pickYear == _month.year && v == _month.month - 1);
          final ok = years || _monthAllowed(_pickYear ?? _month.year, v);
          return GestureDetector(
            onTap: !ok
                ? null
                : () => setState(() {
                    if (years) {
                      _pickYear = v;
                      _pickStage = 2;
                    } else {
                      _month = DateTime(_pickYear ?? _month.year, v + 1);
                      _pickStage = 0;
                    }
                  }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? accent : widget.tone.tint,
                borderRadius: BorderRadius.all(Radius.circular(DS.radius(16))),
              ),
              child: Text(
                years ? '$v' : _monthsShort[v],
                style: TypeTokens.style(
                  16,
                  on ? FontWeight.w700 : FontWeight.w500,
                  color: !ok
                      ? DesignColors.textDisabled
                      : on
                      ? DesignColors.onPrimary
                      : DesignColors.textStrong,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<DateTime> _cells() {
    final first = DateTime(_month.year, _month.month);
    final lead = first.weekday - 1;
    final startDay = first.subtract(Duration(days: lead));
    return [
      for (var i = 0; i < 42; i++)
        DateTime(startDay.year, startDay.month, startDay.day + i),
    ];
  }

  _RangeRules get _rules => _RangeRules(start: widget.start, end: widget.end, min: widget.min, max: widget.max, single: widget.single, onChange: widget.onChange);

  bool _canGoPrev() =>
      widget.min == null ||
      DateTime(
        _month.year,
        _month.month,
      ).isAfter(DateTime(widget.min!.year, widget.min!.month));

  bool _canGoNext() =>
      widget.max == null ||
      DateTime(
        _month.year,
        _month.month,
      ).isBefore(DateTime(widget.max!.year, widget.max!.month));

  @override
  Widget build(BuildContext context) {
    final cells = _cells();
    final rules = _rules;
    final tone = widget.tone;
    final accent = tone.g2;
    final today = _day(widget.today ?? DateTime.now());
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            _navButton(Icons.chevron_left_rounded, 'Previous month', _canGoPrev(), () => setState(() => _month = DateTime(_month.year, _month.month - 1))),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: !widget.allowJump
                    ? null
                    : () => setState(() {
                        _pickYear = null;
                        _pickStage = _pickStage == 0 ? 1 : 0;
                      }),
                child: SizedBox(
                  height: DS.s(44),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _pickStage == 2 ? '${_pickYear ?? _month.year}' : '${_months[_month.month - 1]}, ${_month.year}',
                            maxLines: 1,
                            softWrap: false,
                            style: Ink3D.text(16, FontWeight.w700, Ink3D.title),
                          ),
                        ),
                      ),
                      if (widget.allowJump) Icon(_pickStage == 0 ? Icons.arrow_drop_down : Icons.arrow_drop_up, color: accent),
                    ],
                  ),
                ),
              ),
            ),
            _navButton(Icons.chevron_right_rounded, 'Next month', _canGoNext(), () => setState(() => _month = DateTime(_month.year, _month.month + 1))),
          ],
        ),
        if (_pickStage != 0)
          _jumpGrid(accent)
        else ...[
          const _WeekdayRow(),
          for (var r = 0; r < 6; r++)
            Padding(
              padding: EdgeInsets.only(top: DS.s(4)),
              child: Row(
                children: [
                  for (var k = 0; k < 7; k++) Expanded(child: _dayCell(rules, tone, cells[r * 7 + k], today, inMonth: cells[r * 7 + k].month == _month.month)),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Widget _navButton(IconData icon, String tip, bool enabled, VoidCallback onTap) => Tooltip(
    message: tip,
    child: Tap3D(
      onTap: enabled ? onTap : null,
      label: tip,
      child: SizedBox(
        width: DS.s(44),
        height: DS.s(44),
        child: Center(
          child: Container(
            width: DS.s(36),
            height: DS.s(36),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: enabled ? [BoxShadow(color: Color(0x669E9E9E), offset: DS.shadowOffset(const Offset(2, 4)), blurRadius: DS.shadowBlur(8))] : null,
              border: enabled ? null : Border.all(color: Ink3D.line),
            ),
            child: Icon(icon, size: DS.s(22), color: enabled ? widget.tone.text : const Color(0xFFC6C9D1)),
          ),
        ),
      ),
    ),
  );
}

class _RangeRules {
  const _RangeRules({required this.start, required this.end, required this.min, required this.max, required this.single, required this.onChange});

  final DateTime? start;
  final DateTime? end;
  final DateTime? min;
  final DateTime? max;
  final bool single;
  final void Function(DateTime? start, DateTime? end) onChange;

  bool allowed(DateTime d) => (min == null || !d.isBefore(min!)) && (max == null || !d.isAfter(max!));

  void tap(DateTime d) {
    if (!allowed(d)) return;
    if (single) {
      onChange(d, d);
      return;
    }
    final s = start;
    final e = end;
    if (s == null || e != null) {
      onChange(d, null);
    } else if (_same(s, d)) {
      onChange(null, null);
    } else if (d.isBefore(s)) {
      onChange(d, null);
    } else {
      onChange(s, d);
    }
  }

  bool isEdge(DateTime d) => _same(start, d) || _same(end, d);

  bool inRange(DateTime d) => start != null && end != null && d.isAfter(start!) && d.isBefore(end!);
}

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow();

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: DS.s(8), bottom: DS.s(2)),
        child: Row(
          children: [
            for (final d in _days)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: DS.s(2)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(d, maxLines: 1, softWrap: false, textScaler: TextScaler.noScaling, style: Ink3D.text(12, FontWeight.w700, Ink3D.hint, letterSpacing: 0)),
                  ),
                ),
              ),
          ],
        ),
      );
}

Widget _dayCell(_RangeRules rules, ListingTone tone, DateTime d, DateTime today, {required bool inMonth}) {
  if (!inMonth) return SizedBox(height: DS.s(38));
  final edge = rules.isEdge(d);
  final range = (edge || rules.inRange(d)) && !rules.single && rules.start != null && rules.end != null;
  final isStart = _same(rules.start, d) || d.weekday == 1;
  final isEnd = _same(rules.end, d) || d.weekday == 7;
  final allowed = rules.allowed(d);
  final isToday = _same(today, d);
  final textColor = edge
      ? Colors.white
      : !allowed
      ? const Color(0xFFC6C9D1)
      : isToday
      ? tone.text
      : Ink3D.body;
  return Semantics(
    button: allowed,
    selected: edge,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: allowed ? () => rules.tap(d) : null,
      child: SizedBox(
        height: DS.s(38),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (range)
              Positioned.fill(
                top: DS.s(3),
                bottom: DS.s(3),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: tone.tint,
                    borderRadius: BorderRadius.horizontal(left: Radius.circular(DS.radius(isStart ? 19 : 0)), right: Radius.circular(DS.radius(isEnd ? 19 : 0))),
                  ),
                ),
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: DS.s(36),
              height: DS.s(36),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: edge ? tone.gradient : null,
                border: isToday && !edge ? Border.all(color: tone.g1, width: DS.s(2)) : null,
                boxShadow: edge ? [BoxShadow(color: tone.shadow.withValues(alpha: 0.5), offset: DS.shadowOffset(const Offset(2, 5)), blurRadius: DS.shadowBlur(8))] : null,
              ),
              child: Text(
                '${d.day}',
                textScaler: TextScaler.noScaling,
                style: Ink3D.text(14, edge || isToday ? FontWeight.w700 : FontWeight.w500, textColor, letterSpacing: 0),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _StackedCalendar extends StatelessWidget {
  const _StackedCalendar({required this.rules, required this.tone, this.today});

  final DateTime? today;

  final _RangeRules rules;
  final ListingTone tone;

  static const int _fallbackMonths = 12;

  DateTime get _first {
    final m = rules.min ?? _day(DateTime.now());
    return DateTime(m.year, m.month);
  }

  int get _count {
    final f = _first;
    final max = rules.max;
    if (max == null) return _fallbackMonths;
    return ((max.year - f.year) * 12 + max.month - f.month + 1).clamp(1, 1200);
  }

  @override
  Widget build(BuildContext context) {
    final today = _day(this.today ?? DateTime.now());
    final first = _first;
    return Column(
      children: [
        const _WeekdayRow(),
        Divider(height: 1, thickness: 1, color: Ink3D.line),
        Expanded(
          child: ListView.builder(
            padding: EdgeInsets.only(bottom: DS.gv(24)),
            itemCount: _count,
            itemBuilder: (context, i) => _month(DateTime(first.year, first.month + i), today),
          ),
        ),
      ],
    );
  }

  Widget _month(DateTime month, DateTime today) {
    final lead = month.weekday - 1;
    final days = DateTime(month.year, month.month + 1, 0).day;
    final rows = ((lead + days) / 7).ceil();
    DateTime at(int i) => DateTime(month.year, month.month, 1 - lead + i);
    return Padding(
      key: TemplateCalendarGrid.monthKey(month.year, month.month),
      padding: EdgeInsets.only(top: DS.gv(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: DS.s(6)),
            child: Semantics(
              header: true,
              child: Text('${_months[month.month - 1]} ${month.year}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title)),
            ),
          ),
          for (var r = 0; r < rows; r++)
            Padding(
              padding: EdgeInsets.only(top: DS.s(4)),
              child: Row(
                children: [
                  for (var k = 0; k < 7; k++) Expanded(child: _dayCell(rules, tone, at(r * 7 + k), today, inMonth: at(r * 7 + k).month == month.month)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
