import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/tokens/owner_tokens.dart';
import '../plan/gate_keys.dart';
import '../plan/plan_gate.dart';
import '../strings/owner_shared_strings.dart';

/// The one calendar look of the owner screens: gradient month header, no day boxes, filled and joined days, legend.
enum CalFill { none, stayApp, stayOwn, blocked, special, driverApp, off, festival }

extension CalFillLook on CalFill {
  Color? get color => switch (this) {
        CalFill.none => null,
        CalFill.stayApp => DesignColors.brandRoyal,
        CalFill.stayOwn => OwnerTokens.calStayOwn,
        CalFill.blocked => OwnerTokens.calHatchLight,
        CalFill.special || CalFill.festival => OwnerTokens.calCreamFill,
        CalFill.driverApp => OwnerTokens.calDriverApp,
        CalFill.off => OwnerTokens.calOffFill,
      };

  Color get ink => switch (this) {
        CalFill.none => Ink3D.title,
        CalFill.stayApp || CalFill.stayOwn || CalFill.driverApp => DesignColors.onPrimary,
        CalFill.blocked => OwnerTokens.calHatchText,
        CalFill.special || CalFill.festival => OwnerTokens.calCreamText,
        CalFill.off => OwnerTokens.calOffText,
      };

  bool get solid => this == CalFill.stayApp || this == CalFill.stayOwn || this == CalFill.driverApp;
}

/// One day. Cells of a week sit with no horizontal gap, so equal neighbours join. It carries no semantics or tap.
class CalendarDayCell extends StatelessWidget {
  const CalendarDayCell({
    super.key,
    required this.day,
    this.fill = CalFill.none,
    this.joinLeft = false,
    this.joinRight = false,
    this.today = false,
    this.selected = false,
    this.muted = false,
    this.dots = const [],
    this.rupee = false,
    this.festivalLine = false,
  });

  static const double height = 40;

  final int day;
  final CalFill fill;
  final bool joinLeft;
  final bool joinRight;
  final bool today;
  final bool selected;
  final bool muted;
  final List<Color> dots;
  final bool rupee;
  final bool festivalLine;

  @override
  Widget build(BuildContext context) {
    final round = Radius.circular(DS.radius(20));
    final radius = BorderRadius.horizontal(left: joinLeft ? Radius.zero : round, right: joinRight ? Radius.zero : round);
    final ink = muted && fill == CalFill.none ? OwnerTokens.calPastText : (today && fill == CalFill.none ? DesignColors.primary : fill.ink);
    final color = fill == CalFill.none && selected ? DesignColors.brandTint : fill.color;
    Widget back = fill == CalFill.blocked
        ? ClipRRect(borderRadius: radius, child: const CustomPaint(painter: CalendarHatchPainter(), size: Size.infinite))
        : DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: radius));
    if (muted && fill != CalFill.none) back = Opacity(opacity: Alpha.v55, child: back);
    final dot = DS.s(6);
    return SizedBox(
      height: DS.s(height),
      child: Stack(
        fit: StackFit.expand,
        children: [
          back,
          if (today || selected)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: today ? DesignColors.primary : DesignColors.brandRoyal, width: DS.s(2.5)),
              ),
            ),
          Center(
            child: Text(
              '$day',
              maxLines: 1,
              softWrap: false,
              style: Ink3D.text(13, today ? FontWeight.w700 : FontWeight.w600, ink, letterSpacing: 0),
            ),
          ),
          if (festivalLine)
            Positioned(
              left: DS.s(10),
              right: DS.s(10),
              top: DS.s(5),
              child: Container(height: DS.s(2), color: OwnerTokens.specialBand),
            ),
          if (rupee)
            Positioned(
              top: DS.s(1),
              right: DS.s(5),
              child: Text('₹', style: Ink3D.text(10, FontWeight.w700, fill.solid ? DesignColors.onPrimary : OwnerTokens.calRupee, letterSpacing: 0)),
            ),
          if (dots.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: DS.s(3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < dots.length; i++) ...[
                    if (i > 0) SizedBox(width: DS.s(3)),
                    Container(
                      width: dot,
                      height: dot,
                      decoration: BoxDecoration(
                        color: dots[i],
                        shape: BoxShape.circle,
                        border: fill.solid ? Border.all(color: DesignColors.surface, width: DS.s(1)) : null,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class CalendarHatchPainter extends CustomPainter {
  const CalendarHatchPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = OwnerTokens.calHatchLight);
    final band = DS.s(5);
    if (band <= 0) return;
    final stripe = Paint()
      ..color = OwnerTokens.calHatchDark
      ..strokeWidth = band;
    final step = band * 2.83;
    for (var x = -size.height; x < size.width + size.height; x += step) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
    }
  }

  @override
  bool shouldRepaint(CalendarHatchPainter oldDelegate) => false;
}

class CalendarWeekdays extends StatelessWidget {
  const CalendarWeekdays({super.key, required this.weekdays});

  final List<String> weekdays;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          for (final w in weekdays)
            Expanded(
              child: Text(w, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.clip, style: Ink3D.text(11, FontWeight.w600, Ink3D.grey, letterSpacing: 0)),
            ),
        ],
      );
}

/// Gradient bar: back arrow, month, next arrow. [locked] puts the Plus pill where the next arrow sits.
class CalendarMonthHeader extends StatelessWidget {
  const CalendarMonthHeader({
    super.key,
    required this.title,
    required this.onBack,
    required this.onNext,
    required this.backLabel,
    required this.nextLabel,
    this.locked = false,
    this.onLockedTap,
    this.lockedLabel,
  });

  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onNext;
  final String backLabel;
  final String nextLabel;
  final bool locked;
  final VoidCallback? onLockedTap;
  final String? lockedLabel;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: ListingTone.indigo.gradient),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: DS.sym(h: 11, v: 10),
            child: Row(
              children: [
                _arrow(Icons.chevron_left_rounded, backLabel, onBack),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(title, maxLines: 1, style: Ink3D.text(18, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                  ),
                ),
                locked && PlanGate.canUpgrade ? _plus() : _arrow(Icons.chevron_right_rounded, nextLabel, onNext),
              ],
            ),
          ),
        ),
      );

  Widget _arrow(IconData icon, String label, VoidCallback? onTap) => Semantics(
        button: true,
        enabled: onTap != null,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: DS.s(48),
            height: DS.s(48),
            child: Center(
              child: Container(
                width: DS.s(42),
                height: DS.s(42),
                decoration: BoxDecoration(color: DesignColors.onPrimary.withValues(alpha: Alpha.soft), shape: BoxShape.circle),
                child: Icon(icon, size: DS.s(26), color: DesignColors.onPrimary.withValues(alpha: onTap == null ? Alpha.v45 : Alpha.full)),
              ),
            ),
          ),
        ),
      );

  Widget _plus() => Semantics(
        button: true,
        label: lockedLabel ?? OwnerSharedStrings.plus,
        excludeSemantics: true,
        onTap: onLockedTap ?? PlanGate.seePlus,
        child: InkWell(
          key: GateKeys.softArrow,
          onTap: onLockedTap ?? PlanGate.seePlus,
          borderRadius: DS.circular(18),
          child: Container(
            constraints: BoxConstraints(minHeight: DS.s(36), minWidth: DS.s(48)),
            padding: DS.sym(h: 12),
            decoration: BoxDecoration(color: DesignColors.onPrimary.withValues(alpha: Alpha.soft), borderRadius: DS.circular(18)),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(OwnerSharedStrings.plus, style: Ink3D.text(12, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
            ),
          ),
        ),
      );
}

class CalendarLegendItem {
  const CalendarLegendItem(this.label, this.fill, {this.color, this.ring});

  final String label;
  final CalFill fill;

  /// Mark colour when it is not the fill colour (the driver's own-trip dot).
  final Color? color;
  final Color? ring;
}

class CalendarLegend extends StatelessWidget {
  const CalendarLegend({super.key, required this.items});

  final List<CalendarLegendItem> items;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: DS.gh(14),
        runSpacing: DS.gv(9),
        children: [for (final i in items) _item(i)],
      );

  Widget _item(CalendarLegendItem i) {
    final size = DS.s(15);
    final mark = i.fill == CalFill.blocked
        ? ClipOval(child: CustomPaint(painter: const CalendarHatchPainter(), size: Size.square(size)))
        : Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: i.color ?? i.fill.color,
              shape: BoxShape.circle,
              border: i.ring == null ? null : Border.all(color: i.ring!, width: DS.s(1.5)),
            ),
          );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        Gap.h(6),
        Text(i.label, style: Ink3D.text(11, FontWeight.w600, Ink3D.sub, letterSpacing: 0)),
      ],
    );
  }
}

class CalendarCard extends StatelessWidget {
  const CalendarCard({super.key, required this.header, required this.body, required this.legend});

  final Widget header;
  final Widget body;
  final Widget legend;

  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(28), boxShadow: DS.shadows(ShadowTokens.elev1)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Material(type: MaterialType.transparency, child: Padding(padding: DS.insets(l: 8, t: 12, r: 8, b: 8), child: body)),
            Container(height: DS.s(1), color: OwnerTokens.calDivider),
            Padding(padding: DS.insets(l: 16, t: 11, r: 16, b: 14), child: legend),
          ],
        ),
      );
}
