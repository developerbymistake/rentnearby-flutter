import '../tokens/home_tokens.dart';
import 'package:bakhli/design/tokens/design_scale.dart';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'art_3d.dart';
import 'pill_buttons_3d.dart';
import 'pill_field.dart';
import '../tokens/card_tokens.dart';

class OptionTileItem {
  const OptionTileItem({required this.label, this.art, this.big});

  final String label;
  final String? art;
  final String? big;
}

// Stay onboarding options: icon-free chips in a wrap (art is ignored).
class OptionTileGrid extends StatelessWidget {
  const OptionTileGrid({
    super.key,
    required this.tone,
    required this.items,
    required this.isSelected,
    required this.onTap,
    this.columns = 3,
    this.errorText,
    this.tileHeight = 44,
  });

  final ListingTone tone;
  final List<OptionTileItem> items;
  final bool Function(int index) isSelected;
  final ValueChanged<int>? onTap;
  final int columns;
  final String? errorText;
  final double tileHeight;

  Widget _chip(int i, bool bad) {
    final item = items[i];
    final on = isSelected(i);
    final big = item.big;
    final text = big == null ? item.label : '$big ${item.label}';
    final h = DS.s(tileHeight, scaled: false);
    return Tap3D(
      onTap: onTap == null ? null : () => onTap!(i),
      label: text,
      selected: on,
      exclude: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: BoxConstraints(minHeight: h),
        padding: DS.sym(h: 18, v: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(h / 2),
          color: on ? null : Form3D.wash(tone, 0.11),
          gradient: on ? tone.gradient : null,
          border: Border.all(color: bad ? Form3D.error : Colors.transparent, width: 1.5),
          boxShadow: on ? DS.shadows([BoxShadow(color: tone.shadow, offset: const Offset(1.1, 3), blurRadius: 6)]) : null,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w600, on ? Colors.white : tone.text, letterSpacing: 0)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = errorText;
    final bad = e != null && e.isNotEmpty;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: DS.gh(10),
          runSpacing: DS.gv(10),
          children: [for (var i = 0; i < items.length; i++) _chip(i, bad)],
        ),
        if (bad) FieldMessage(error: e),
      ],
    );
  }
}

class GradientOptionCard extends StatelessWidget {
  const GradientOptionCard({super.key, required this.tone, required this.art, required this.label, required this.selected, required this.onTap, this.height = 80});

  final ListingTone tone;
  final String art;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final double height;

  static const double topRoom = 26;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final f12 = DS.f(12);
    final h = DS.s(height) + (scaler.scale(f12) - f12) * 2.4;
    final narrow = MediaQuery.sizeOf(context).width < Form3D.narrow;
    return Padding(
      padding: EdgeInsets.only(top: DS.s(topRoom)),
      child: Tap3D(
        onTap: onTap,
        label: label,
        selected: selected,
        exclude: true,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              height: h,
              alignment: Alignment.bottomLeft,
              padding: DS.insets(l: 8, r: 8, b: 9),
              decoration: BoxDecoration(
                borderRadius: DS.br(CardRadius.card),
                gradient: tone.gradient,
                boxShadow: selected
                    ? DS.shadows([
                        BoxShadow(color: tone.shadow, offset: const Offset(1.1, 6), blurRadius: 12),
                        BoxShadow(color: tone.g2, spreadRadius: 5),
                        const BoxShadow(color: Colors.white, spreadRadius: 3),
                      ])
                    : null,
              ),
              child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w700, Colors.white, letterSpacing: 0, height: 1.2)),
            ),
            Positioned(left: DS.s(4), top: DS.s(narrow ? -18 : -topRoom), child: Art3D(asset: art, size: narrow ? 48 : 62, shadowBlur: 4, shadowOffset: const Offset(3, 5), shadowAlpha: 0.28)),
            Positioned(
              right: DS.s(8),
              top: DS.s(8),
              child: Container(
                width: DS.s(20),
                height: DS.s(20),
                decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? Colors.white : Colors.white.withValues(alpha: 0.4)),
                child: selected ? Icon(Icons.check_rounded, size: DS.s(14), color: tone.button) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.tone,
    required this.label,
    required this.selected,
    required this.onTap,
    this.check = false,
    this.outlined = false,
    this.height = ControlSizes.chip,
    this.topLabel,
    this.enabled = true,
    this.leadingArt,
    this.trailingIcon,
    this.fill,
  });

  final ListingTone tone;
  final String label;
  final bool selected;

  final Color? fill;
  final VoidCallback? onTap;
  final bool check;
  final String? leadingArt;
  final IconData? trailingIcon;
  final bool outlined;
  final double height;
  final String? topLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final top = topLabel;
    final live = enabled && onTap != null;
    final ink = selected ? Colors.white : (outlined ? Ink3D.body : tone.text);
    final h = DS.s(top == null ? height : (height < 64 ? 64.0 : height));
    final Widget content = top == null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (check && selected) ...[Icon(Icons.check_rounded, size: DS.s(15), color: Colors.white), SizedBox(width: DS.s(6))],
              if (leadingArt != null) ...[ExcludeSemantics(child: Art3D(asset: leadingArt!, size: 18, shadowBlur: 2, shadowOffset: const Offset(1, 2))), SizedBox(width: DS.s(6))],
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w600, ink, letterSpacing: 0))),
              if (trailingIcon != null) ...[SizedBox(width: DS.s(2)), Icon(trailingIcon, size: DS.s(18), color: ink)],
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(top, maxLines: 1, style: Ink3D.text(11, FontWeight.w600, ink.withValues(alpha: selected ? 0.92 : 0.8), letterSpacing: 0, height: 1.2)),
              Text(label, maxLines: 1, style: Ink3D.text(16, FontWeight.w700, ink, letterSpacing: 0, height: 1.25)),
            ],
          );
    final pill = Container(
      constraints: BoxConstraints(minHeight: h, minWidth: top == null ? 0 : DS.s(52)),
      padding: DS.sym(h: top == null ? 14 : 10, v: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(top == null ? h / 2 : DS.radius(20)),
        color: selected ? null : fill ?? (outlined ? Colors.white : Form3D.wash(tone, 0.11)),
        gradient: selected ? tone.gradient : null,
        border: Border.all(color: outlined && !selected ? Form3D.outline : Colors.transparent, width: 1.5),
        boxShadow: selected && live ? DS.shadows([BoxShadow(color: tone.shadow, offset: const Offset(1.1, 3), blurRadius: 6)]) : null,
      ),
      child: Center(widthFactor: 1, heightFactor: 1, child: content),
    );
    return Tap3D(
      onTap: live ? onTap : null,
      label: top == null ? label : '$top $label',
      selected: selected,
      exclude: true,
      child: live ? pill : Opacity(opacity: 0.45, child: pill),
    );
  }
}

class SegmentPills extends StatelessWidget {
  const SegmentPills({super.key, required this.tone, required this.labels, required this.selected, required this.onTap, this.columns, this.height = 48, this.errorRing = false});

  final ListingTone tone;
  final List<String> labels;
  final int? selected;
  final ValueChanged<int>? onTap;
  final int? columns;
  final double height;
  final bool errorRing;

  Widget _cell(int i) {
    final on = i == selected;
    return Tap3D(
      onTap: onTap == null ? null : () => onTap!(i),
      label: labels[i],
      selected: on,
      exclude: true,
      child: Container(
        height: DS.s(height),
        alignment: Alignment.center,
        padding: DS.sym(h: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(DS.s(height) / 2),
          color: on ? null : Form3D.fill,
          gradient: on ? tone.gradient : null,
          border: Border.all(color: errorRing ? Form3D.error : Colors.transparent, width: DS.s(2)),
          boxShadow: on ? DS.shadows([BoxShadow(color: tone.shadow, offset: const Offset(1.1, 4), blurRadius: 8)]) : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(labels[i], maxLines: 1, softWrap: false, style: Ink3D.text(16, FontWeight.w700, on ? Colors.white : Form3D.label, letterSpacing: 0)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cols = columns ?? labels.length;
    final rows = (labels.length / cols).ceil();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < rows; r++)
          Padding(
            padding: EdgeInsets.only(top: r == 0 ? 0 : DS.gv(10)),
            child: Row(
              children: [
                for (var c = 0; c < cols; c++) ...[
                  if (c > 0) Gap.h(10),
                  Expanded(child: r * cols + c < labels.length ? _cell(r * cols + c) : const SizedBox.shrink()),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class DashedAddRow3D extends StatelessWidget {
  const DashedAddRow3D({super.key, required this.tone, required this.label, required this.onTap, this.trailing, this.enabled = true, this.margin = const EdgeInsets.fromLTRB(18, 20, 18, 0)});

  final ListingTone tone;
  final String label;
  final VoidCallback? onTap;
  final String? trailing;
  final bool enabled;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final live = enabled && onTap != null;
    final t = trailing;
    final u = DS.s(1);
    final row = CustomPaint(
      painter: DashedRRectPainter(
        line: Form3D.wash(tone, 0.5),
        fill: Form3D.wash(tone, 0.06),
        radius: BorderRadius.all(Radius.circular(CardRadius.uniformValue * u)),
        stroke: 2 * u,
        dash: 7 * u,
        gap: 5 * u,
      ),
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(58)),
        padding: DS.sym(h: 16, v: 8),
        child: Row(
          children: [
            Container(
              width: DS.s(30),
              height: DS.s(30),
              decoration: BoxDecoration(shape: BoxShape.circle, gradient: tone.gradient),
              child: Icon(Icons.add_rounded, size: DS.s(20), color: Colors.white),
            ),
            SizedBox(width: DS.s(12)),
            Expanded(child: FitOrWrap3D(text: label, style: Ink3D.text(14.5, FontWeight.w700, tone.text, letterSpacing: 0))),
            if (t != null && t.isNotEmpty)
              Padding(
                padding: EdgeInsets.only(left: DS.s(8)),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: DS.s(124)),
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(t, maxLines: 1, style: Ink3D.text(12, FontWeight.w600, Form3D.muted, letterSpacing: 0))),
                ),
              ),
          ],
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(margin.left), DS.gv(margin.top), DS.s(margin.right), DS.gv(margin.bottom)),
      child: Tap3D(onTap: live ? onTap : null, child: live ? row : Opacity(opacity: 0.5, child: row)),
    );
  }
}

class DashedRRectPainter extends CustomPainter {
  const DashedRRectPainter({required this.line, required this.fill, required this.radius, required this.stroke, required this.dash, required this.gap});

  final Color line;
  final Color fill;
  final BorderRadius radius;
  final double stroke;
  final double dash;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final box = radius.toRRect((Offset.zero & size).deflate(stroke / 2));
    if (fill.a > 0) canvas.drawRRect(box, Paint()..color = fill);
    final pen = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final path = Path()..addRRect(box);
    for (final ui.PathMetric m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + dash), pen);
        d += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(DashedRRectPainter old) =>
      old.line != line || old.fill != fill || old.radius != radius || old.stroke != stroke || old.dash != dash || old.gap != gap;
}
