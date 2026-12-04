import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../owner_core/calendar/models/calendar_models.dart';
import '../../../../design/tokens/owner_tokens.dart';
import '../../../owner_core/money/money_note_math.dart';
import '../../../owner_core/money/money_notes_fields.dart';
import '../../../owner_core/plan/gate_keys.dart';
import '../../../owner_core/plan/plan_gate.dart';
import '../../../owner_core/strings/owner_shared_strings.dart';
import '../../strings/stay_calendar_strings.dart';
import '../../widgets/stay_widgets.dart';

enum StayTileKind { app, own, blocked, cancelled }

abstract final class StayCalArt {
  static String rule(String? label) {
    if (label == null) return ListingArt.calendar;
    return label.toLowerCase().contains('diwali') ? ListingArt.diyaLamp : ListingArt.star;
  }
}

abstract final class StayCalKit {
  static const KitTone blue = KitTone.brand;
}

abstract final class StayCalInk {
  static const Color app = Color(0xFF1E5FD0);
  static const Color own = Color(0xFF6B3FB5);
  static const Color blocked = Color(0xFF555B6E);
  static const Color due = Color(0xFFA8560A);
  static const Color paid = Color(0xFF157347);
  static const Color bad = StayLook.redText;
  static const Color appTile = Color(0xFFE8F0FF);
  static const Color ownTile = Color(0xFFF0E9FD);
  static const Color blockedTile = Color(0xFFE9EAF0);
  static const Color cancelledTile = Color(0xFFF3F4F7);
  static const Color cancelledText = Color(0xFF9AA0B8);
}

class StayPageGround extends StatelessWidget {
  const StayPageGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
        child: DecoratedBox(decoration: BoxDecoration(gradient: FlowLook.pageGradient()), child: child),
      );
}

// Pushed calendar pages: below a short window (split screen, tablet landscape) the header drops
// its subtitle and the bottom bar scrolls as the last item of the body.
class StayCalScaffold extends StatelessWidget {
  const StayCalScaffold({super.key, required this.header, required this.body, this.bar});

  static double get shortBelow => DS.s(480);

  final Widget Function(bool compact) header;
  final Widget Function(BuildContext context, Widget? inlineBar) body;
  final Widget? bar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      body: StayPageGround(
        child: LayoutBuilder(
          builder: (context, box) {
            final short = box.maxHeight < shortBelow;
            final b = bar;
            return Column(
              children: [
                header(short),
                Expanded(child: body(context, short ? b : null)),
                if (!short && b != null) b,
              ],
            );
          },
        ),
      ),
    );
  }
}

class StayCalHeader extends StatelessWidget {
  const StayCalHeader({super.key, required this.title, this.subtitle, this.trailing, this.onBack, this.compact = false, this.plus = false});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  final bool compact;
  final bool plus;

  @override
  Widget build(BuildContext context) {
    final sub = compact ? '' : (subtitle ?? '');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlainHeader(title: title, trailing: trailing, onBack: onBack),
        if (sub.isNotEmpty || plus)
          Padding(
            padding: DS.insets(l: 20, t: 8, r: 20, b: 2),
            child: Row(
              children: [
                Expanded(child: Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(11.5, FontWeight.w500, Ink3D.sub, letterSpacing: 0))),
                if (plus) ...[Gap.h(8), const StayPlusTag()],
              ],
            ),
          )
        else
          Gap.v(6),
      ],
    );
  }
}

class StayPlusTag extends StatelessWidget {
  const StayPlusTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 9, v: 3),
        decoration: BoxDecoration(color: StayLook.indigoSoft, borderRadius: DS.circular(10)),
        child: Text(OwnerSharedStrings.plus, style: Ink3D.text(11, FontWeight.w700, StayLook.indigoText, letterSpacing: 0)),
      );
}

class StayHeaderPills extends StatelessWidget {
  const StayHeaderPills({super.key, required this.onPast});

  final VoidCallback onPast;

  @override
  Widget build(BuildContext context) => Semantics(
        label: StayCalendarStrings.pastBookings,
        button: true,
        excludeSemantics: true,
        onTap: onPast,
        child: StayPill(label: StayCalendarStrings.past, kind: StayPillKind.outline, onTap: onPast),
      );
}

abstract final class StayTileLook {
  static (Color, Color) colors(StayTileKind k) => switch (k) {
        StayTileKind.app => (StayCalInk.appTile, DesignColors.brandNavy),
        StayTileKind.own => (StayCalInk.ownTile, StayCalInk.own),
        StayTileKind.blocked => (StayCalInk.blockedTile, StayCalInk.blocked),
        StayTileKind.cancelled => (StayCalInk.cancelledTile, StayCalInk.cancelledText),
      };

  static StayTileKind of(CalendarEntry e) => e.cancelled ? StayTileKind.cancelled : (e.isAuto ? StayTileKind.app : StayTileKind.own);
}

class StayDateTile extends StatelessWidget {
  const StayDateTile({super.key, required this.top, required this.bottom, required this.kind});

  final String top;
  final String bottom;
  final StayTileKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = StayTileLook.colors(kind);
    return ExcludeSemantics(
      child: Container(
        width: DS.s(48),
        constraints: BoxConstraints(minHeight: DS.s(52)),
        padding: DS.sym(v: 6),
        decoration: BoxDecoration(color: bg, borderRadius: DS.circular(15)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(top, maxLines: 1, style: Ink3D.text(16, FontWeight.w800, fg, letterSpacing: 0))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(bottom, maxLines: 1, style: Ink3D.text(9, FontWeight.w800, fg, letterSpacing: 0.4))),
          ],
        ),
      ),
    );
  }
}

class StayTag extends StatelessWidget {
  const StayTag({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: DS.s(8), height: DS.s(8), decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          Gap.h(5),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(10.5, FontWeight.w700, color, letterSpacing: 0))),
        ],
      );
}

class StayMoneyTag extends StatelessWidget {
  const StayMoneyTag({super.key, required this.chip, required this.amount});

  final MoneyChip chip;
  final int amount;

  @override
  Widget build(BuildContext context) {
    final text = BalanceChip.textOf(chip, amount);
    if (text == null) return const SizedBox.shrink();
    final color = switch (chip) {
      MoneyChip.toCollect => StayCalInk.due,
      MoneyChip.paidInFull => StayCalInk.paid,
      _ => StayCalInk.blocked,
    };
    return StayTag(label: text, color: color);
  }
}

class StayKindChip extends StatelessWidget {
  const StayKindChip({super.key, required this.label, required this.kind});

  final String label;
  final StayTileKind kind;

  static Widget of(CalendarEntry e) =>
      StayKindChip(label: e.isAuto ? StayCalendarStrings.fromApp : StayCalendarStrings.addedByYou, kind: e.isAuto ? StayTileKind.app : StayTileKind.own);

  static const Widget blocked = StayKindChip(label: StayCalendarStrings.legendBlocked, kind: StayTileKind.blocked);
  static const Widget cancelled = StayKindChip(label: StayCalendarStrings.cancelled, kind: StayTileKind.cancelled);

  @override
  Widget build(BuildContext context) => StayTag(
        label: label,
        color: switch (kind) {
          StayTileKind.app => StayCalInk.app,
          StayTileKind.own => StayCalInk.own,
          StayTileKind.blocked => StayCalInk.blocked,
          StayTileKind.cancelled => StayCalInk.bad,
        },
      );
}

class StaySoftChip extends StatelessWidget {
  const StaySoftChip({super.key, required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 8, v: 3),
        decoration: BoxDecoration(color: bg, borderRadius: DS.circular(10)),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(10.5, FontWeight.w700, fg, letterSpacing: 0)),
      );
}

class StayEntryRow extends StatelessWidget {
  const StayEntryRow({
    super.key,
    required this.tileTop,
    required this.tileBottom,
    required this.kind,
    required this.title,
    this.sub,
    this.chips = const [],
    this.trailing,
    this.onTap,
    this.semantics,
    this.dim = false,
    this.chevron = false,
  });

  final String tileTop;
  final String tileBottom;
  final StayTileKind kind;
  final String title;
  final String? sub;
  final List<Widget> chips;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? semantics;
  final bool dim;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: DS.sym(h: 14, v: 12),
      child: Row(
        children: [
          StayDateTile(top: tileTop, bottom: tileBottom, kind: kind),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w700, dim ? Ink3D.grey : Ink3D.title, letterSpacing: 0)),
                if (sub != null && sub!.isNotEmpty)
                  Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(11, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                if (chips.isNotEmpty) ...[
                  Gap.v(4),
                  Wrap(spacing: DS.gh(12), runSpacing: DS.gv(4), children: chips),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[Gap.h(8), Flexible(flex: 0, child: trailing!)],
          if (chevron) ...[Gap.h(6), ExcludeSemantics(child: Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint))],
        ],
      ),
    );
    final tappable = onTap == null ? body : InkWell(onTap: onTap, child: body);
    return Semantics(
      button: onTap != null,
      label: semantics,
      child: Opacity(opacity: dim ? Alpha.v72 : Alpha.full, child: tappable),
    );
  }
}

class StayCardSegment extends StatelessWidget {
  const StayCardSegment({super.key, required this.child, required this.first, required this.last, this.margin});

  final Widget child;
  final bool first;
  final bool last;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    final r = DS.radius(PlainCard.radius);
    return Container(
      margin: margin ?? DS.insets(l: 18, r: 18),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: first ? Radius.circular(r) : Radius.zero,
          topRight: first ? Radius.circular(r) : Radius.zero,
          bottomLeft: last ? Radius.circular(r) : Radius.zero,
          bottomRight: last ? Radius.circular(r) : Radius.zero,
        ),
        boxShadow: DS.shadows(ShadowTokens.elev1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!first) Divider(height: DS.s(1), thickness: DS.s(1), color: StayLook.rowLine),
          child,
        ],
      ),
    );
  }
}

class StayGroupHeader extends StatelessWidget {
  const StayGroupHeader({super.key, required this.title, this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.insets(l: 22, t: 16, r: 22, b: 8),
        child: Row(
          children: [
            Expanded(child: Text(title, style: Ink3D.text(11, FontWeight.w800, Ink3D.grey, letterSpacing: 0.6))),
            if (count != null) Text('$count', style: Ink3D.text(11, FontWeight.w800, Ink3D.title, letterSpacing: 0)),
          ],
        ),
      );
}

class StayKv extends StatelessWidget {
  const StayKv({super.key, required this.label, required this.value, this.trailing, this.divider = true, this.bold = true});

  final String label;
  final String value;
  final Widget? trailing;
  final bool divider;
  final bool bold;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(v: 10),
        decoration: divider ? BoxDecoration(border: Border(top: BorderSide(color: StayLook.rowLine, width: DS.s(1)))) : null,
        child: Row(
          children: [
            Text(label, style: Ink3D.text(11.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
            Gap.h(12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: trailing ??
                    Text(value,
                        textAlign: TextAlign.end,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Ink3D.text(12, bold ? FontWeight.w700 : FontWeight.w500, Ink3D.title, letterSpacing: 0)),
              ),
            ),
          ],
        ),
      );
}

class StayNote extends StatelessWidget {
  const StayNote({super.key, required this.text, this.art = ListingArt.shield, this.margin});

  final String text;
  final String art;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin ?? DS.insets(l: 18, t: 14, r: 18),
        padding: DS.sym(h: 14, v: 12),
        decoration: BoxDecoration(color: DesignColors.brandTint, borderRadius: DS.circular(20)),
        child: Row(
          children: [
            ExcludeSemantics(child: Art3D(asset: art, size: 30)),
            Gap.h(10),
            Expanded(child: Text(text, style: Ink3D.text(11.5, FontWeight.w600, DesignColors.brandNavy, height: 1.4, letterSpacing: 0))),
          ],
        ),
      );
}

class StaySmallLine extends StatelessWidget {
  const StaySmallLine({super.key, required this.text, this.art, this.margin});

  final String text;
  final String? art;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin ?? DS.insets(l: 22, t: 10, r: 22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (art != null) ...[ExcludeSemantics(child: Art3D(asset: art!, size: 14)), Gap.h(6)],
            Expanded(child: Text(text, style: Ink3D.text(10.5, FontWeight.w500, Ink3D.grey, height: 1.4, letterSpacing: 0))),
          ],
        ),
      );
}

class StayLineButton extends StatelessWidget {
  const StayLineButton({super.key, required this.label, required this.onTap, this.danger = false});

  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final ink = !on ? Ink3D.grey : (danger ? StayLook.redText : DesignColors.brandNavy);
    return Semantics(
      button: true,
      enabled: on,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(48)),
          padding: DS.sym(h: 12, v: 8),
          decoration: BoxDecoration(
            color: on ? DesignColors.surface : StayLook.rowLine,
            borderRadius: DS.circular(27),
            border: on ? Border.all(color: danger ? StayLook.dangerLine : DesignColors.brandRoyal, width: DS.s(1.5)) : null,
          ),
          child: Center(
            heightFactor: 1,
            child: Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w700, ink, letterSpacing: 0)),
          ),
        ),
      ),
    );
  }
}

class StayCalBar extends StatelessWidget {
  const StayCalBar({super.key, required this.primary, this.secondary, this.onPrimary, this.onSecondary, this.secondaryDanger = false});

  final String primary;
  final String? secondary;
  final VoidCallback? onPrimary;
  final VoidCallback? onSecondary;
  final bool secondaryDanger;

  @override
  Widget build(BuildContext context) {
    final second = secondary;
    return Container(
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(24))),
        boxShadow: DS.shadows(Ink3D.topEdge),
      ),
      padding: EdgeInsets.fromLTRB(DS.s(14), DS.s(12), DS.s(14), MediaQuery.viewPaddingOf(context).bottom + DS.s(12)),
      child: Row(
        children: [
          if (second != null) ...[
            Expanded(child: StayLineButton(label: second, danger: secondaryDanger, onTap: onSecondary)),
            Gap.h(10),
          ],
          Expanded(child: PrimaryButton(label: primary, tone: StayCalKit.blue, compact: true, onPressed: onPrimary)),
        ],
      ),
    );
  }
}

class StayMeterTiles extends StatelessWidget {
  const StayMeterTiles({super.key, required this.entries, required this.blocks});

  final Meter? entries;
  final Meter? blocks;

  @override
  Widget build(BuildContext context) {
    final off = !PlanGate.paymentOn;
    final tiles = <(String, String?)>[];
    final e = entries;
    final b = blocks;
    if (e != null) {
      tiles.add((off ? StayCalendarStrings.bookingsAddedOff(e.used) : StayCalendarStrings.meterCount(e.used, e.limit), off ? null : StayCalendarStrings.bookingsYouAdded));
    }
    if (b != null) {
      tiles.add((
        off ? StayCalendarStrings.blocksOff(b.used) : StayCalendarStrings.meterCount(b.used, b.limit),
        off ? null : (b.limit == 1 ? StayCalendarStrings.blockedRange : StayCalendarStrings.blockedRanges),
      ));
    }
    if (tiles.isEmpty) return const SizedBox.shrink();
    return StayStatCard(stats: tiles, margin: DS.insets(l: 18, t: 14, r: 18));
  }
}

class StayStatCard extends StatelessWidget {
  const StayStatCard({super.key, required this.stats, required this.margin});

  final List<(String, String?)> stats;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => PlainCard(
        margin: margin,
        padding: DS.sym(v: 10),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0) Container(width: DS.s(1), color: StayLook.rowLine),
                Expanded(
                  child: Padding(
                    padding: DS.sym(h: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(stats[i].$1, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w800, Ink3D.title, letterSpacing: 0)),
                        if (stats[i].$2 != null)
                          Text(stats[i].$2!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(10.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
}

class StayWarnBox extends StatelessWidget {
  const StayWarnBox({super.key, required this.text, this.art = ListingArt.calendar, this.trailing, this.margin, this.stripe = true});

  final String text;
  final String? art;
  final Widget? trailing;
  final EdgeInsets? margin;
  final bool stripe;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(20), boxShadow: DS.shadows(ShadowTokens.elev1)),
        child: ClipRRect(
          borderRadius: DS.circular(20),
          child: Container(
            padding: DS.sym(h: 14, v: 12),
            decoration: stripe ? BoxDecoration(border: Border(left: BorderSide(color: OwnerTokens.moneyDueBar, width: DS.s(5)))) : null,
            child: Row(
              children: [
                if (art != null) ...[ExcludeSemantics(child: Art3D(asset: art!, size: 26)), Gap.h(10)],
                Expanded(child: Text(text, style: Ink3D.text(11.5, FontWeight.w600, stripe ? StayLook.amberText : Ink3D.sub, height: 1.4, letterSpacing: 0))),
                if (trailing != null) ...[Gap.h(8), trailing!],
              ],
            ),
          ),
        ),
      );
}

class StayAmberRow extends StatelessWidget {
  const StayAmberRow({super.key, required this.text, this.onSeePlus, this.margin, this.stripe = true});

  final String text;
  final VoidCallback? onSeePlus;
  final EdgeInsets? margin;
  final bool stripe;

  @override
  Widget build(BuildContext context) {
    if (!PlanGate.canUpgrade) return const SizedBox.shrink();
    return KeyedSubtree(
      key: GateKeys.softRow,
      child: StayWarnBox(
        text: text,
        art: stripe ? ListingArt.calendar : null,
        stripe: stripe,
        margin: margin,
        trailing: KeyedSubtree(
          key: GateKeys.seePlus,
          child: StayPill(label: OwnerSharedStrings.seePlus, kind: stripe ? StayPillKind.indigo : StayPillKind.outline, onTap: onSeePlus ?? PlanGate.seePlus),
        ),
      ),
    );
  }
}

class StayEmpty extends StatelessWidget {
  const StayEmpty({super.key, required this.art, required this.line, this.margin});

  final String art;
  final String line;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin ?? DS.insets(l: 24, t: 56, r: 24, b: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Art3D(asset: art, size: 76)),
            Gap.v(14),
            Text(line, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w500, Ink3D.grey, height: 1.4, letterSpacing: 0)),
          ],
        ),
      );
}

class StayChipFor extends StatelessWidget {
  const StayChipFor({super.key, required this.entry});

  final CalendarEntry entry;

  @override
  Widget build(BuildContext context) => StayMoneyTag(chip: entry.chip, amount: entry.chipAmount);
}
