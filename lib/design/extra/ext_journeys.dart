import 'package:flutter/material.dart';
import 'package:bakhli/design/tokens/design_colors.dart';

import '../tokens/listing_palette.dart';
import 'art_3d.dart';
import 'meals_card_v.dart';
import 'motion_kit.dart';
import 'pill_buttons_3d.dart';
import '../tokens/design_scale.dart';
import '../tokens/card_tokens.dart';

abstract final class JourneyArt {
  static const String automobile = 'assets/images/design/travel3d/automobile.png';

  static String forVehicle(String? name, [int? seats]) {
    final v = (name ?? '').toLowerCase();
    if (v.contains('bus') || v.contains('tempo') || v.contains('traveller') || v.contains('traveler') || (seats ?? 0) >= 10) return ListingArt.bus;
    if (v.contains('suv') || v.contains('innova') || v.contains('ertiga') || v.contains('scorpio') || (seats ?? 0) >= 6) return automobile;
    return ListingArt.taxi;
  }
}

abstract final class JourneyInk {
  static List<BoxShadow> get sheetShadow => [BoxShadow(color: Color(0x2E000000), offset: DS.shadowOffset(const Offset(0, -4)), blurRadius: DS.shadowBlur(24))];
  static const Color ok = Color(0xFF2E7D32);
  static const Color bad = Color(0xFFC2410C);
  static const Color booked = DesignColors.brandNavy;
  static const Color changeLine = Color(0xFFF57C00);
  static const Color warnLine = Color(0xFFFF8A3D);
  static const Color warnFill = Color(0xFFFFF1DE);
  static const Color warnText = Color(0xFF6A4A1A);
  static const Color errFill = Color(0xFFFFE9EA);
  static const Color errText = Color(0xFF9E2A30);
  static const Color lowFill = Color(0xFFE3F4E4);
  static const Color radioOff = Color(0xFFD5D8E0);
  static const Color skeleton = Color(0xFFEFE6E3);

  static ListingTone legTone(int legIndex, {bool unavailable = false}) {
    if (unavailable) return ListingTone.cF;
    return (legIndex - 1).abs().isEven ? ListingTone.coral : ListingTone.indigo;
  }

  static Color lineFor(ListingTone t) => identical(t, ListingTone.cF) ? warnLine : t.g1;
}

class JourneyChip3D extends StatelessWidget {
  const JourneyChip3D({super.key, required this.label, this.onTap, this.filled = false, this.tone, this.icon, this.busy = false});

  final String label;
  final VoidCallback? onTap;
  final bool filled;
  final ListingTone? tone;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? ListingTone.indigo;
    final fg = filled ? Colors.white : Ink3D.copy;
    final chip = Container(
      constraints: BoxConstraints(minHeight: DS.s(44)),
      padding: EdgeInsets.symmetric(horizontal: DS.s(16), vertical: DS.s(8)),
      decoration: BoxDecoration(
        color: filled ? null : Form3D.fill,
        gradient: filled ? t.gradient : null,
        borderRadius: DS.circular(22),
        boxShadow: filled ? [BoxShadow(color: t.shadow, offset: DS.shadowOffset(const Offset(1.1, 4)), blurRadius: DS.shadowBlur(8))] : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy)
            Padding(padding: EdgeInsets.only(right: DS.s(6)), child: SizedBox(width: DS.s(14), height: DS.s(14), child: CircularProgressIndicator(strokeWidth: DS.s(2), color: fg)))
          else if (icon != null)
            Padding(padding: EdgeInsets.only(right: DS.s(4)), child: Icon(icon, size: DS.s(16), color: fg)),
          Flexible(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w700, fg, letterSpacing: 0))),
        ],
      ),
    );
    if (onTap == null) return chip;
    return Tap3D(onTap: busy ? null : onTap, label: label, child: chip);
  }
}

class JourneyCardSkeleton extends StatelessWidget {
  const JourneyCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    const bone = JourneyInk.skeleton;
    Widget box(double w, double h, [double r = 14]) => Container(width: DS.s(w), height: DS.s(h), decoration: BoxDecoration(color: bone, borderRadius: DS.circular(r)));
    final left = DS.s(narrow ? 124.0 : 156.0);
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(14), DS.s(58), DS.s(14), DS.s(8)),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: DS.s(172),
            decoration: BoxDecoration(color: Colors.white, borderRadius: DS.br(kMealsRadius), boxShadow: DS.shadows(Form3D.cardShadow)),
          ),
          Positioned(left: DS.s(8), top: DS.s(-46), child: box(narrow ? 108 : 140, narrow ? 108 : 140, 70)),
          Positioned(left: left, top: DS.s(26), child: box(narrow ? 110 : 150, 18)),
          Positioned(left: left, top: DS.s(56), child: box(110, 13)),
          Positioned(left: left, top: DS.s(80), child: box(narrow ? 100 : 130, 13)),
          Positioned(left: DS.s(20), right: DS.s(20), bottom: DS.s(16), child: box(double.infinity, 30, 15)),
        ],
      ),
    );
  }
}

class JourneyPillSkeleton extends StatelessWidget {
  const JourneyPillSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Container(
        height: DS.s(44),
        margin: EdgeInsets.fromLTRB(DS.s(16), DS.gv(18), DS.s(16), 0),
        decoration: BoxDecoration(color: JourneyInk.skeleton, borderRadius: DS.circular(22)),
      );
}

class JourneyEmpty3D extends StatelessWidget {
  const JourneyEmpty3D({
    super.key,
    required this.art,
    required this.title,
    this.body,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.tone,
    this.compact = false,
    this.artSize,
  });

  final double? artSize;
  final String art;
  final String title;
  final String? body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final ListingTone? tone;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? ListingTone.indigo;
    final size = artSize ?? (compact ? 142.0 : 180.0);
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(30), artSize != null ? DS.s(8) : (compact ? DS.s(18) : DS.s(40)), DS.s(30), DS.s(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Art3D(asset: art, size: size, halo: size - 2, haloColor: t.halo, shadowBlur: 10, shadowOffset: const Offset(8, 12)),
          Gap.v(compact ? 12 : 16),
          Text(title, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(compact ? 19 : 22, FontWeight.w700, Ink3D.title, height: 1.25)),
          if (body != null && body!.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(6)),
              child: Text(body!, textAlign: TextAlign.center, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.copy, height: 1.45)),
            ),
          if (actionLabel != null)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(22)),
              child: SizedBox(width: DS.s(230), child: GradientPillButton(tone: t, label: actionLabel!, onTap: onAction, height: 52, fontSize: 15)),
            ),
          if (secondaryLabel != null)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(12)),
              child: SizedBox(width: DS.s(230), child: WhitePillButton(tone: t, label: secondaryLabel!, onTap: onSecondary, height: 52, fontSize: 15)),
            ),
        ],
      ),
    );
  }
}

class JourneyBanner3D extends StatelessWidget {
  const JourneyBanner3D({super.key, required this.text, this.art = ListingArt.worldMap, this.error = false, this.title, this.linkLabel, this.onLink, this.button});

  final String text;
  final String art;
  final bool error;
  final String? title;
  final String? linkLabel;
  final VoidCallback? onLink;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final fg = error ? JourneyInk.errText : JourneyInk.warnText;
    final row = Row(
      children: [
        Art3D(asset: art, size: 34, shadowBlur: 2, shadowOffset: const Offset(1, 2), shadowAlpha: 0.25),
        Gap.h(10),
        Expanded(
          child: title == null
              ? Text(text, style: Ink3D.text(13, FontWeight.w600, fg, height: 1.35))
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title!, style: Ink3D.text(13, FontWeight.w700, fg, height: 1.35)),
                    Text(text, style: Ink3D.text(13, FontWeight.w500, fg, height: 1.35)),
                  ],
                ),
        ),
        if (linkLabel != null)
          Tap3D(
            onTap: onLink,
            label: linkLabel,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: DS.s(44), minHeight: DS.s(44)),
              child: Center(widthFactor: 1, child: Padding(padding: EdgeInsets.only(left: DS.s(8)), child: Text(linkLabel!, style: Ink3D.text(13, FontWeight.w700, ListingTone.indigo.text)))),
            ),
          ),
      ],
    );
    return Container(
      margin: EdgeInsets.fromLTRB(DS.s(16), DS.gv(14), DS.s(16), 0),
      padding: EdgeInsets.fromLTRB(DS.s(14), linkLabel == null ? DS.s(12) : DS.s(4), DS.s(14), linkLabel == null ? DS.s(12) : DS.s(4)),
      decoration: BoxDecoration(
        color: error ? JourneyInk.errFill : JourneyInk.warnFill,
        borderRadius: DS.br(CardRadius.card),
        boxShadow: [BoxShadow(color: Color(0x339E9E9E), offset: DS.shadowOffset(const Offset(1.1, 1.1)), blurRadius: DS.shadowBlur(10))],
      ),
      child: button == null
          ? row
          : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [row, Gap.v(10), button!]),
    );
  }
}

class JourneyDock3D extends StatelessWidget {
  const JourneyDock3D({super.key, required this.children, this.maxWidth = 720});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(16))),
        boxShadow: [BoxShadow(color: Color(0x599E9E9E), offset: DS.shadowOffset(const Offset(0, -2)), blurRadius: DS.shadowBlur(16))],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(14), DS.s(18), DS.s(16) + bottom),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: DS.s(maxWidth)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ),
    );
  }
}

class JourneyPayLine extends StatelessWidget {
  const JourneyPayLine(this.text, {super.key, this.center = true});

  final String text;
  final bool center;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: DS.gv(8)),
        child: Text(text, textAlign: center ? TextAlign.center : TextAlign.start, style: Ink3D.text(11, FontWeight.w400, Ink3D.grey, height: 1.35)),
      );
}

class JourneyDriverPickSkeleton extends StatelessWidget {
  const JourneyDriverPickSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    Widget box(double w, double h, double r) => Container(width: DS.s(w), height: DS.s(h), decoration: BoxDecoration(color: JourneyInk.skeleton, borderRadius: DS.circular(r)));
    return Container(
      margin: EdgeInsets.only(top: DS.gv(10)),
      height: DS.s(74),
      padding: EdgeInsets.symmetric(horizontal: DS.s(14), vertical: DS.s(12)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: DS.br(CardRadius.card),
        boxShadow: [BoxShadow(color: Color(0x479E9E9E), offset: DS.shadowOffset(const Offset(1.1, 1.1)), blurRadius: DS.shadowBlur(10))],
      ),
      child: Row(
        children: [
          box(50, 50, 16),
          Gap.h(12),
          Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [box(130, 14, 7), Gap.v(8), box(150, 11, 6)]),
        ],
      ),
    );
  }
}

// Road timeline row: gutter (line + marker) on the left, content on the right.
enum RoadMark { none, start, end, change }

class JourneyRoadRow extends StatelessWidget {
  const JourneyRoadRow({super.key, required this.child, this.mark = RoadMark.none, this.above, this.below, this.dashedAbove = false, this.dashedBelow = false, this.faded = false});

  final Widget child;
  final RoadMark mark;
  final Color? above;
  final Color? below;
  final bool dashedAbove;
  final bool dashedBelow;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final row = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: DS.s(30), child: CustomPaint(painter: _RoadGutter(mark, above, below, dashedAbove, dashedBelow))),
          Gap.h(12),
          Expanded(child: child),
        ],
      ),
    );
    return faded ? Opacity(opacity: 0.38, child: row) : row;
  }
}

class _RoadGutter extends CustomPainter {
  _RoadGutter(this.mark, this.above, this.below, this.dashedAbove, this.dashedBelow);

  final RoadMark mark;
  final Color? above;
  final Color? below;
  final bool dashedAbove;
  final bool dashedBelow;

  @override
  void paint(Canvas canvas, Size size) {
    final x = DS.s(15.5);
    final mid = size.height / 2;
    final p = Paint()..strokeWidth = DS.s(3);
    void line(double a, double b, Color c, bool dashed) {
      p.color = c;
      if (!dashed) {
        canvas.drawLine(Offset(x, a), Offset(x, b), p);
        return;
      }
      var y = a;
      while (y < b) {
        canvas.drawLine(Offset(x, y), Offset(x, (y + DS.s(7)).clamp(a, b)), p);
        y += DS.s(12);
      }
    }

    if (above != null) line(0, mark == RoadMark.none ? size.height : mid, above!, dashedAbove);
    if (below != null) line(mark == RoadMark.none ? 0 : mid, size.height, below!, dashedBelow);
    if (mark == RoadMark.none) return;
    final c = Offset(x, mid);
    switch (mark) {
      case RoadMark.start:
        canvas.drawCircle(c, DS.s(9), Paint()..color = Colors.white);
        canvas.drawCircle(c, DS.s(8), Paint()
          ..color = ListingTone.indigo.text
          ..style = PaintingStyle.stroke
          ..strokeWidth = DS.s(4));
      case RoadMark.end:
        canvas.drawCircle(c, DS.s(10), Paint()..color = ListingTone.indigo.text);
      case RoadMark.change:
        canvas.drawCircle(c, DS.s(9), Paint()..color = Colors.white);
        canvas.drawCircle(c, DS.s(8), Paint()
          ..color = JourneyInk.changeLine
          ..style = PaintingStyle.stroke
          ..strokeWidth = DS.s(4));
      case RoadMark.none:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _RoadGutter o) => o.mark != mark || o.above != above || o.below != below || o.dashedAbove != dashedAbove || o.dashedBelow != dashedBelow;
}

class JourneyRoadPlace extends StatelessWidget {
  const JourneyRoadPlace({super.key, required this.title, this.caption, this.tag, this.note});

  final String title;
  final String? caption;
  final String? tag;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: DS.gv(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title)),
            if (tag != null) Text(tag!, style: Ink3D.text(12, FontWeight.w700, const Color(0xFFB35C00))),
            if (caption != null) Text(caption!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, Ink3D.sub)),
            if (note != null) Text(note!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, Ink3D.sub)),
          ],
        ),
      );
}

class JourneyRoadStretch extends StatelessWidget {
  const JourneyRoadStretch({super.key, required this.tone, required this.art, required this.title, this.lines = const [], this.sketch, this.selected = false, this.onTap});

  final ListingTone tone;
  final String art;
  final String title;
  final List<String> lines;
  final Widget? sketch;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: DS.circular(18),
        boxShadow: DS.shadows(Ink3D.softShadow),
      ),
      foregroundDecoration: selected ? BoxDecoration(borderRadius: DS.circular(18), border: Border.all(color: ListingTone.indigo.g2, width: DS.s(2.5))) : null,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(left: BorderSide(color: tone.g1, width: DS.s(5)))),
        child: Padding(
          padding: DS.insets(l: 16, t: 12, r: 14, b: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w700, Ink3D.title, height: 1.25)),
              for (final l in lines)
                Padding(padding: EdgeInsets.only(top: DS.gv(2)), child: Text(l, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, Ink3D.sub, height: 1.4))),
              if (sketch != null) Padding(padding: EdgeInsets.only(top: DS.gv(8)), child: sketch),
            ],
          ),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: DS.gv(6)),
          child: SizedBox(width: double.infinity, child: card),
        ),
      ),
    );
  }
}

class JourneyGapCard3D extends StatelessWidget {
  const JourneyGapCard3D({super.key, required this.title, this.tag, this.body, required this.actionLabel, this.onAction});

  final String title;
  final String? tag;
  final String? body;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = ListingTone.indigo;
    final narrow = MediaQuery.sizeOf(context).width < 340;
    final art = narrow ? 92.0 : 112.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(14), DS.s(58), DS.s(14), 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(22), DS.s(18), DS.s(18)),
            decoration: BoxDecoration(color: Colors.white, borderRadius: DS.br(kMealsRadius), boxShadow: [BoxShadow(color: Color(0x4D9E9E9E), offset: DS.shadowOffset(const Offset(1.1, 1.1)), blurRadius: DS.shadowBlur(10))]),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: DS.s(62)),
                  child: Padding(
                    padding: EdgeInsets.only(left: DS.s(art + 6)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, height: 1.3)),
                        if (tag != null) Padding(padding: EdgeInsets.only(top: DS.gv(2)), child: Text(tag!, maxLines: 2, style: Ink3D.text(12.5, FontWeight.w600, t.text))),
                      ],
                    ),
                  ),
                ),
                if (body != null)
                  Padding(padding: EdgeInsets.only(top: DS.gv(12)), child: Text(body!, maxLines: 4, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.copy, height: 1.4))),
                Gap.v(16),
                WhitePillButton(tone: t, label: actionLabel, height: 52, fontSize: 15, onTap: onAction),
              ],
            ),
          ),
          Positioned(left: DS.s(8), top: DS.s(-46), child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, color: t.halo), child: SizedBox(width: DS.s(art), height: DS.s(art))))),
          Positioned(left: DS.s(8), top: DS.s(-50), child: IgnorePointer(child: Art3D(asset: ListingArt.taxi, size: art, shadowBlur: 6, shadowOffset: const Offset(5, 8)))),
        ],
      ),
    );
  }
}

class JourneyRailCard3D extends StatelessWidget {
  const JourneyRailCard3D({
    super.key,
    required this.tone,
    required this.title,
    required this.lines,
    required this.buttonLabel,
    this.art,
    this.photo,
    this.sticker,
    this.number,
    this.unit = '',
    this.onTap,
    this.onButtonTap,
    this.width = 160,
  });

  final ListingTone tone;
  final String title;
  final List<String> lines;
  final String buttonLabel;
  final String? art;
  final Widget? photo;
  final String? sticker;
  final String? number;
  final String unit;
  final VoidCallback? onTap;
  final VoidCallback? onButtonTap;
  final double width;

  static EdgeInsets get cellPadding => EdgeInsets.fromLTRB(DS.s(8), DS.s(46), DS.s(8), DS.s(14));

  static double heightFor(BuildContext context) => DS.s(300) + (MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.2) - 1) * DS.s(90);

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2);
    final n = number;
    final card = DecoratedBox(
      decoration: BoxDecoration(borderRadius: DS.br(kMealsRadius), gradient: tone.gradient, boxShadow: tone.glow(blur: 8)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(15), DS.s(64), DS.s(15), DS.s(12)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(17, FontWeight.w700, white, height: 1.3)),
            Gap.v(4),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: scaler.scale(DS.f(12)) * 1.5 * 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final l in lines.take(2))
                    Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w500, white, height: 1.5)),
                ],
              ),
            ),
            Gap.v(6),
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: scaler.scale(DS.s(30))),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: n == null || n.isEmpty ? const SizedBox.shrink() : PriceLine(number: n, unit: unit, numberSize: 24),
              ),
            ),
            Gap.v(8),
            WhitePillButton(tone: tone, label: buttonLabel, onTap: onButtonTap ?? onTap, onGradient: true, height: 34, fontSize: 13),
          ],
        ),
      ),
    );
    final halo = DecoratedBox(
      decoration: BoxDecoration(shape: BoxShape.circle, color: white.withValues(alpha: 0.22)),
      child: SizedBox(width: DS.s(112), height: DS.s(112)),
    );
    final p = photo;
    final a = art;
    final body = SizedBox(
      width: DS.s(width),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(padding: cellPadding, child: card),
          if (p != null) ...[
            Positioned(left: DS.s(6), top: 0, child: IgnorePointer(child: halo)),
            Positioned(left: DS.s(12), top: DS.s(2), child: IgnorePointer(child: PhotoSticker(photo: p, sticker: sticker ?? '', size: 100, stickerSize: 52, stickerOffset: const Offset(66, 64)))),
          ] else if (a != null) ...[
            Positioned(left: DS.s(6), top: 0, child: IgnorePointer(child: halo)),
            Positioned(left: DS.s(8), top: DS.s(-6), child: IgnorePointer(child: Art3D(asset: a, size: 110, shadowBlur: 5, shadowOffset: const Offset(4, 6), shadowAlpha: 0.22))),
          ],
        ],
      ),
    );
    final clamped = MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Align(alignment: Alignment.topLeft, child: body));
    if (onTap == null) return clamped;
    return PressScale(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: clamped));
  }
}
