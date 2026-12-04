import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../utils/money_format.dart';
import '../../owner_core/calendar/models/calendar_models.dart';
import '../../owner_core/look/owner_look.dart';
import '../../owner_core/money/money_block.dart';
import '../../owner_core/money/money_note_math.dart';
import '../../owner_core/money/money_notes_fields.dart';
import '../../owner_core/plan/gate_keys.dart';
import '../../owner_core/plan/plan_gate.dart';
import '../../owner_core/strings/owner_shared_strings.dart';
import '../../owner_core/ui/owner_ui.dart';
import '../strings/taxi_calendar_strings.dart';
import '../widgets/taxi_page.dart';
import '../widgets/taxi_see_plus.dart';
import 'taxi_trip_text.dart';

abstract final class TaxiCal {
  static const ListingPalette palette = ListingPalette.indigo;
  static Color get page => OwnerUi.headerFill;
  static Color get accent => palette.text;
  static Color get tileFill => palette.tint;
  static Color get ownDot => ListingPalette.coral.g2;
  static const Color appDot = OwnerLook.appDot;
  static const Color festival = OwnerLook.specialBand;
  static Color get greenFill => ListingTone.forest.tint;
  static Color get greenText => ListingTone.forest.text;
  static const Color amber = OwnerLook.amber;
  static const Color amberFill = OwnerLook.amberSoft;
  static const Color greyFill = OwnerLook.greySoft;
  static const Color softFill = OwnerLook.gateBox;
  static Color get tealFill => ListingPalette.teal.tint;
  static Color get tealText => ListingPalette.teal.text;
  static OwnerLook get look => OwnerLook.blue;
  static KitTone get kit => KitTone.brand;
  static LinearGradient get hero => palette.gradient;

  static bool get isPlus => PlanGate.paymentOn && !PlanGate.canUpgrade;

  static BoxDecoration card() => BoxDecoration(color: DesignColors.surface, borderRadius: OwnerUi.radius, boxShadow: OwnerUi.shadow);
}

enum TaxiBadgeKind { fromApp, addedByYou, confirmed, cancelled, plus }

class TaxiBadge extends StatelessWidget {
  const TaxiBadge({super.key, required this.kind, this.flat = false});

  final TaxiBadgeKind kind;

  /// Dot and words (pushed pages); false = the filled pill of the tabs.
  final bool flat;

  static TaxiBadgeKind of(CalendarEntry e) => e.isAuto ? TaxiBadgeKind.fromApp : TaxiBadgeKind.addedByYou;

  @override
  Widget build(BuildContext context) {
    final (text, bg, fg) = switch (kind) {
      TaxiBadgeKind.fromApp => (OwnerSharedStrings.fromApp, TaxiCal.greenFill, TaxiCal.greenText),
      TaxiBadgeKind.addedByYou => (OwnerSharedStrings.addedByYou, ListingPalette.coral.tint, ListingPalette.coral.text),
      TaxiBadgeKind.confirmed => (TaxiCalendarStrings.confirmed, TaxiCal.tileFill, TaxiCal.accent),
      TaxiBadgeKind.cancelled => (OwnerSharedStrings.cancelled, TaxiCal.greyFill, Ink3D.grey),
      TaxiBadgeKind.plus => (OwnerSharedStrings.plus, TaxiCal.tileFill, TaxiCal.accent),
    };
    if (flat) {
      return TaxiDotTag(
        label: text,
        color: switch (kind) {
          TaxiBadgeKind.fromApp => TaxiTagInk.green,
          TaxiBadgeKind.cancelled => TaxiTagInk.grey,
          _ => TaxiTagInk.blue,
        },
      );
    }
    return Container(
      padding: DS.sym(h: 8, v: 3),
      decoration: BoxDecoration(color: bg, borderRadius: DS.circular(10)),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(10.5, FontWeight.w700, fg, letterSpacing: 0)),
    );
  }
}

class TaxiPlusPill extends StatelessWidget {
  const TaxiPlusPill({super.key});

  @override
  Widget build(BuildContext context) {
    if (!TaxiCal.isPlus) return const SizedBox.shrink();
    return Text(OwnerSharedStrings.plus, style: Ink3D.text(12, FontWeight.w700, TaxiCal.accent, letterSpacing: 0));
  }
}

class TaxiDateTile extends StatelessWidget {
  const TaxiDateTile({super.key, required this.top, required this.bottom, this.muted = false});

  final String top;
  final String bottom;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final color = muted ? Ink3D.hint : DesignColors.primary;
    return Container(
      width: DS.s(46),
      padding: DS.sym(v: 6),
      decoration: BoxDecoration(color: muted ? TaxiCal.greyFill : DesignColors.brandTint, borderRadius: DS.circular(14)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(top, maxLines: 1, style: Ink3D.text(16, FontWeight.w700, color, height: 1.1, letterSpacing: 0))),
          if (bottom.isNotEmpty) Text(bottom, maxLines: 1, style: Ink3D.text(9, FontWeight.w700, color, letterSpacing: 0.5)),
        ],
      ),
    );
  }
}

class TaxiChip extends StatelessWidget {
  const TaxiChip({super.key, required this.entry, this.markCancelled = true, this.flat = false});

  final CalendarEntry entry;
  final bool markCancelled;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final chip = TaxiTripText.chip(entry);
    final amount = TaxiTripText.chipAmount(entry);
    final cancelled = markCancelled && entry.cancelled;
    if (!flat) return BalanceChip(chip: chip, amount: amount, cancelled: cancelled);
    final money = BalanceChip.textOf(chip, amount);
    final text = cancelled
        ? (chip == MoneyChip.received && money != null ? '${OwnerSharedStrings.cancelled} · $money' : OwnerSharedStrings.cancelled)
        : money;
    if (text == null) return const SizedBox.shrink();
    return TaxiDotTag(
      label: text,
      color: cancelled
          ? TaxiTagInk.grey
          : switch (chip) {
              MoneyChip.toCollect => TaxiTagInk.amber,
              MoneyChip.paidInFull => TaxiTagInk.green,
              _ => TaxiTagInk.grey,
            },
    );
  }
}

class TaxiTripRow extends StatelessWidget {
  const TaxiTripRow({
    super.key,
    required this.entry,
    required this.line,
    this.tile,
    this.trailing,
    this.chipInline = false,
    this.chipBelow = false,
    this.onTap,
    this.badgeTop = false,
    this.padding,
    this.flat = false,
    this.below,
  });

  final CalendarEntry entry;
  final String line;
  final ({String top, String bottom})? tile;
  final Widget? trailing;
  final bool chipInline;
  final bool chipBelow;
  final bool badgeTop;
  final VoidCallback? onTap;
  final EdgeInsets? padding;
  final bool flat;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final t = tile ?? TaxiTripText.dateTile(entry);
    final muted = entry.cancelled;
    final badges = Wrap(
      spacing: DS.gh(flat ? 14 : 6),
      runSpacing: DS.gv(4),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TaxiBadge(kind: TaxiBadge.of(entry), flat: flat),
        if (chipInline) TaxiChip(entry: entry, flat: flat),
      ],
    );
    final line1 = Row(
        children: [
          TaxiDateTile(top: t.top, bottom: t.bottom, muted: muted),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (badgeTop) ...[badges, Gap.v(4)],
                Text(TaxiTripText.title(entry),
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w700, muted ? Ink3D.grey : Ink3D.title, letterSpacing: 0)),
                if (line.isNotEmpty)
                  Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(11.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                if (!badgeTop) ...[Gap.v(4), badges],
                if (chipBelow) ...[Gap.v(6), TaxiChip(entry: entry, flat: flat)],
              ],
            ),
          ),
          if (trailing != null) ...[Gap.h(8), trailing!],
        ],
    );
    final under = below;
    final body = Padding(
      padding: padding ?? DS.sym(h: 14, v: 12),
      child: under == null ? line1 : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [line1, Gap.v(8), under]),
    );
    return Semantics(
      button: onTap != null,
      label: TaxiTripText.semantics(entry),
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

class TaxiAmount extends StatelessWidget {
  const TaxiAmount({super.key, required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) =>
      Text(Money.exact(amount), maxLines: 1, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0));
}

/// One row of a grouped list drawn inside a white card: top corners on the first row, bottom on the last.
class TaxiCardSegment extends StatelessWidget {
  const TaxiCardSegment({super.key, required this.child, required this.first, required this.last});

  final Widget child;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final r = DS.radius(24);
    final radius = BorderRadius.only(
      topLeft: Radius.circular(first ? r : 0),
      topRight: Radius.circular(first ? r : 0),
      bottomLeft: Radius.circular(last ? r : 0),
      bottomRight: Radius.circular(last ? r : 0),
    );
    return Container(
      margin: EdgeInsets.only(bottom: last ? DS.gv(14) : 0),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: radius,
        boxShadow: last ? OwnerUi.shadow : null,
        border: first ? null : Border(top: BorderSide(color: Ink3D.line, width: DS.s(1))),
      ),
      child: ClipRRect(borderRadius: radius, child: Material(color: Colors.transparent, child: child)),
    );
  }
}

class TaxiSectionLabel extends StatelessWidget {
  const TaxiSectionLabel({super.key, required this.text, this.count});

  final String text;
  final int? count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.insets(l: 4, t: 6, r: 4, b: 8),
        child: Row(
          children: [
            Expanded(child: Text(text, style: Ink3D.text(11, FontWeight.w700, Ink3D.grey, letterSpacing: 0.8))),
            if (count != null) Text('$count', style: Ink3D.text(11, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          ],
        ),
      );
}

class TaxiTitleRow extends StatelessWidget {
  const TaxiTitleRow({super.key, required this.title, this.sub, this.padding});

  final String title;
  final String? sub;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding ?? DS.insets(t: 18, b: 10),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: DS.gh(8),
          children: [
            Text(title, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            if (sub != null && sub!.isNotEmpty)
              Padding(padding: EdgeInsets.only(bottom: DS.s(2)), child: Text(sub!, style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, letterSpacing: 0))),
          ],
        ),
      );
}

class TaxiKv extends StatelessWidget {
  const TaxiKv({super.key, required this.label, this.value, this.trailing, this.divider = true});

  final String label;
  final String? value;
  final Widget? trailing;
  final bool divider;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(v: 9),
        decoration: BoxDecoration(border: divider ? Border(top: BorderSide(color: Ink3D.line, width: DS.s(1))) : null),
        child: Semantics(
          label: '$label, ${value ?? ''}',
          excludeSemantics: trailing == null,
          child: Row(
            children: [
              Text(label, style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
              Gap.h(12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: trailing ??
                      Text(value ?? TaxiCalendarStrings.dash,
                          textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                ),
              ),
            ],
          ),
        ),
      );
}

class TaxiNoteCard extends StatelessWidget {
  const TaxiNoteCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 14, v: 12),
        decoration: BoxDecoration(color: TaxiCal.tileFill, borderRadius: DS.circular(16)),
        child: Row(
          children: [
            Art3D(asset: ListingArt.pushpin, size: 34),
            Gap.h(12),
            Expanded(child: Text(text, style: Ink3D.text(12, FontWeight.w600, TaxiCal.accent, height: 1.4, letterSpacing: 0))),
          ],
        ),
      );
}

class TaxiShieldNote extends StatelessWidget {
  const TaxiShieldNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 14, v: 12),
        decoration: BoxDecoration(color: TaxiCal.tealFill, borderRadius: DS.circular(14)),
        child: Row(
          children: [
            Art3D(asset: ListingArt.shield, size: 24),
            Gap.h(10),
            Expanded(child: Text(text, style: Ink3D.text(11.5, FontWeight.w600, TaxiCal.tealText, height: 1.4, letterSpacing: 0))),
          ],
        ),
      );
}

class TaxiFootLine extends StatelessWidget {
  const TaxiFootLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.sym(h: 4, v: 8),
        child: Text(text, style: Ink3D.text(11, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
      );
}

class TaxiWhitePillButton extends StatelessWidget {
  const TaxiWhitePillButton({super.key, required this.label, required this.onTap, this.semantics});

  final String label;
  final VoidCallback onTap;
  final String? semantics;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: semantics ?? label,
        excludeSemantics: true,
        child: Container(
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(22), boxShadow: DS.shadows(Ink3D.whiteBtn)),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: DS.circular(22),
              child: Container(
                constraints: BoxConstraints(minHeight: DS.s(44)),
                padding: DS.sym(h: 16, v: 10),
                child: Center(widthFactor: 1, child: Text(label, style: Ink3D.text(13, FontWeight.w700, TaxiCal.accent, letterSpacing: 0))),
              ),
            ),
          ),
        ),
      );
}

class TaxiSmallOutline extends StatelessWidget {
  const TaxiSmallOutline({super.key, required this.label, required this.onTap, this.semantics});

  final String label;
  final VoidCallback? onTap;
  final String? semantics;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: semantics ?? label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: DS.circular(16),
          child: Container(
            constraints: BoxConstraints(minHeight: DS.s(32)),
            padding: DS.sym(h: 12, v: 6),
            decoration: BoxDecoration(
              color: DesignColors.surface,
              borderRadius: DS.circular(16),
              border: Border.all(color: DesignColors.primary, width: DS.s(1.2)),
            ),
            child: Center(widthFactor: 1, child: Text(label, maxLines: 1, style: Ink3D.text(12, FontWeight.w700, DesignColors.primary, letterSpacing: 0))),
          ),
        ),
      );
}

class TaxiBottomActions extends StatelessWidget {
  const TaxiBottomActions({super.key, required this.children, this.vertical = false});

  final List<Widget> children;
  final bool vertical;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: DesignColors.surface,
          borderRadius: DS.br(BorderRadius.vertical(top: Radius.circular(CardRadius.sheetValue))),
          boxShadow: DS.shadows(Ink3D.topEdge),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(DS.s(14), DS.s(12), DS.s(14), DS.s(14) + MediaQuery.paddingOf(context).bottom),
          child: vertical
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) Gap.v(10),
                      children[i],
                    ],
                  ],
                )
              : Row(
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0) Gap.h(12),
                      Expanded(child: children[i]),
                    ],
                  ],
                ),
        ),
      );
}

class TaxiMoneyTiles extends StatelessWidget {
  const TaxiMoneyTiles({super.key, required this.booked, required this.received, required this.toCollect, this.locked = false, this.onToCollect});

  final int booked;
  final int received;
  final int toCollect;
  final bool locked;
  final VoidCallback? onToCollect;

  @override
  Widget build(BuildContext context) => MoneyBlock(
        bookedLabel: TaxiCalendarStrings.booked,
        receivedLabel: TaxiCalendarStrings.received,
        toCollectLabel: TaxiCalendarStrings.toCollect,
        toCollectOpenLabel: TaxiCalendarStrings.toCollectOpen,
        hiddenAmount: TaxiCalendarStrings.hiddenAmount,
        booked: booked,
        received: received,
        toCollect: toCollect,
        locked: locked,
        onToCollect: onToCollect,
      );
}

class TaxiMoneyCard extends StatelessWidget {
  const TaxiMoneyCard({
    super.key,
    required this.month,
    required this.locked,
    this.booked = 0,
    this.received = 0,
    this.toCollect = 0,
    this.onOpen,
    this.onToCollect,
    this.body,
  });

  final DateTime month;
  final bool locked;
  final int booked;
  final int received;
  final int toCollect;
  final VoidCallback? onOpen;
  final VoidCallback? onToCollect;
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      key: locked ? GateKeys.softCard : null,
      padding: DS.all(14),
      decoration: TaxiCal.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Art3D(asset: ListingArt.moneyBag, size: 36),
              Gap.h(10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(TaxiCalendarStrings.thisMonth, style: Ink3D.text(14.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                    Text(locked ? TaxiCalendarStrings.bookedReceivedToCollect : TaxiCalendarStrings.monthOnlyYou(month),
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(11, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                  ],
                ),
              ),
              if (locked) const TaxiSeePlus() else if (TaxiCal.isPlus) const TaxiBadge(kind: TaxiBadgeKind.plus),
            ],
          ),
          Gap.v(12),
          TaxiMoneyTiles(booked: booked, received: received, toCollect: toCollect, locked: locked, onToCollect: onToCollect),
          ?body,
          if (locked) ...[
            Gap.v(10),
            Text(TaxiCalendarStrings.lockedLine, style: Ink3D.text(11, FontWeight.w500, Ink3D.grey, height: 1.4, letterSpacing: 0)),
          ],
        ],
      ),
    );
    if (locked || onOpen == null) return card;
    return Semantics(
      button: true,
      child: InkWell(onTap: onOpen, borderRadius: OwnerUi.radius, child: card),
    );
  }
}

class TaxiMeterTile extends StatelessWidget {
  const TaxiMeterTile({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 12, v: 10),
        decoration: TaxiCal.card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, maxLines: 1, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(11, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
          ],
        ),
      );
}

class TaxiMeterPair extends StatelessWidget {
  const TaxiMeterPair({super.key, required this.left, required this.right});

  final TaxiMeterTile left;
  final TaxiMeterTile right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: left), Gap.h(10), Expanded(child: right)],
        ),
      );
}
