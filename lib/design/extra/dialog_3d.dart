import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../tokens/design_colors.dart';
import '../tokens/listing_palette.dart';
import 'art_3d.dart';
import 'pill_buttons_3d.dart';
import 'package:bakhli/design/tokens/design_scale.dart';
import '../tokens/card_tokens.dart';

class DialogLine {
  const DialogLine(this.text, {this.art});

  final String text;
  final String? art;
}

class Dialog3D extends StatelessWidget {
  static const double actionFontSize = 15;

  const Dialog3D({
    super.key,
    required this.tone,
    required this.title,
    this.art,
    this.body,
    this.content,
    this.lines = const [],
    this.note,
    this.primaryLabel,
    this.onPrimary,
    this.primaryDanger = false,
    this.primaryEnabled = true,
    this.primaryLoading = false,
    this.secondaryLabel,
    this.onSecondary,
    this.secondaryDanger = false,
    this.tertiaryLabel,
    this.onTertiary,
    this.stacked = false,
    this.minBodyLines = 2,
    this.primaryKey,
    this.secondaryKey,
    this.actions,
    this.actionsHorizontal = false,
    this.label,
    this.leftAlign = false,
    this.artDanger = false,
    this.familyCorner = false,
    this.tight = false,
    this.secondaryNeutral = false,
    this.titleSize = 21,
    this.artInside = false,
    this.artSize = 88,
  });

  final ListingTone tone;
  final String title;
  final String? art;
  final String? body;
  final Widget? content;
  final List<DialogLine> lines;
  final String? note;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final bool primaryDanger;
  final bool primaryEnabled;
  final bool primaryLoading;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool secondaryDanger;
  final String? tertiaryLabel;
  final VoidCallback? onTertiary;
  final bool stacked;
  final int minBodyLines;
  final Key? primaryKey;
  final Key? secondaryKey;
  // Ready-made buttons (legacy dialogs); replaces the label buttons.
  final List<Widget>? actions;
  final bool actionsHorizontal;
  // Small caps line above the title (pickers).
  final String? label;
  final bool leftAlign;
  final bool artDanger;
  final bool familyCorner;
  final bool tight;
  final bool secondaryNeutral;
  final double titleSize;

  /// Art drawn inside the card above the title (no halo) instead of floating over its top edge.
  final bool artInside;
  final double artSize;

  static double get artRoom => DS.s(66);

  static Future<T?> show<T>(BuildContext context, {required WidgetBuilder builder, bool barrierDismissible = true}) =>
      showGeneralDialog<T>(
        context: context,
        barrierDismissible: barrierDismissible,
        barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
        barrierColor: DesignColors.scrim,
        transitionDuration: const Duration(milliseconds: 150),
        pageBuilder: (ctx, _, _) => DialogKeyboardRoom(child: builder(ctx)),
        transitionBuilder: (ctx, anim, _, child) => BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 4 * anim.value, sigmaY: 4 * anim.value),
          child: FadeTransition(opacity: anim, child: child),
        ),
      );

  Widget? _buttons() {
    final custom = actions;
    if (custom != null) {
      if (custom.isEmpty) return null;
      if (actionsHorizontal) return PillButtonRow(stackUnder: 200, children: custom);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < custom.length; i++) ...[if (i > 0) Gap.v(10), custom[i]],
        ],
      );
    }
    final h = artInside ? 54.0 : (stacked ? 48.0 : 50.0);
    final primary = primaryLabel == null
        ? null
        : GradientPillButton(
            key: primaryKey,
            tone: tone,
            label: primaryLabel!,
            onTap: onPrimary,
            danger: primaryDanger,
            enabled: primaryEnabled,
            loading: primaryLoading,
            height: h,
            fontSize: actionFontSize,
          );
    final secondary = secondaryLabel == null
        ? null
        : WhitePillButton(key: secondaryKey, tone: tone, label: secondaryLabel!, onTap: onSecondary, danger: secondaryDanger, neutral: secondaryNeutral, height: h, fontSize: actionFontSize);
    final tertiary = tertiaryLabel == null ? null : WhitePillButton(tone: tone, label: tertiaryLabel!, onTap: onTertiary, height: h, fontSize: actionFontSize);
    final list = <Widget>[?primary, ?secondary, ?tertiary];
    if (list.isEmpty) return null;
    if (stacked || tertiary != null) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < list.length; i++) ...[if (i > 0) Gap.v(10), list[i]],
        ],
      );
    }
    return PillButtonRow(stackUnder: 200, children: [?secondary, ?primary]);
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final a = art;
    final floating = artInside ? null : a;
    final simple = lines.isEmpty && content == null && !stacked && floating != null && !leftAlign;
    final align = leftAlign ? TextAlign.left : TextAlign.center;
    final buttons = _buttons();
    final top = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (artInside && a != null)
          Padding(
            padding: EdgeInsets.only(bottom: DS.s(10)),
            child: Align(
              alignment: leftAlign ? Alignment.centerLeft : Alignment.center,
              child: ExcludeSemantics(child: Art3D(asset: a, size: artSize, shadowBlur: 5, shadowOffset: const Offset(3, 6))),
            ),
          ),
        if (label != null)
          Padding(
            padding: EdgeInsets.only(bottom: DS.s(2)),
            child: Text(label!, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w600, Ink3D.grey, letterSpacing: 0.3)),
          ),
        Semantics(
          header: true,
          namesRoute: true,
          child: Text(
            title,
            textAlign: align,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: label != null ? Ink3D.text(24, FontWeight.w700, tone.text, height: 1.25) : Ink3D.text(titleSize, FontWeight.w700, Ink3D.title, height: 1.25),
          ),
        ),
        if (body != null)
          Padding(
            padding: EdgeInsets.only(top: DS.s(10)),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: simple ? minBodyLines * DS.f(14.5) * 1.5 * scale : 0),
              child: Text(body!, textAlign: align, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.copy, height: 1.5)),
            ),
          ),
        if (note != null)
          Padding(
            padding: EdgeInsets.only(top: DS.s(6)),
            child: Text(note!, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, const Color(0xFF8A8F99), height: 1.4)),
          ),
        if (lines.isNotEmpty)
          Container(
            margin: EdgeInsets.only(top: DS.s(10)),
            padding: EdgeInsets.symmetric(horizontal: DS.s(14), vertical: DS.s(10)),
            decoration: BoxDecoration(color: DesignColors.scaffold, borderRadius: DS.circular(16)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final l in lines)
                  Padding(
                    padding: EdgeInsets.symmetric(vertical: DS.s(4)),
                    child: Row(
                      children: [
                        if (l.art != null) ...[Image.asset(l.art!, width: DS.s(26), height: DS.s(26), fit: BoxFit.contain), SizedBox(width: DS.s(10))],
                        Expanded(child: Text(l.text, style: Ink3D.text(13, FontWeight.w500, Ink3D.body, height: 1.35))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (content != null) Padding(padding: EdgeInsets.only(top: DS.s(12)), child: content),
      ],
    );
    final card = Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: simple && !tight ? DS.s(300) : 0),
      padding: EdgeInsets.fromLTRB(DS.s(22), DS.s(floating != null ? 84 : 26), DS.s(22), DS.s(22)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: familyCorner ? BusyOverlay3D.radius : DS.circular(28),
        boxShadow: [BoxShadow(color: Color(0x40000000), offset: DS.shadowOffset(const Offset(0, 10)), blurRadius: DS.shadowBlur(30))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          top,
          if (buttons != null) Padding(padding: EdgeInsets.only(top: DS.s(22)), child: buttons),
        ],
      ),
    );
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: DS.s(18), vertical: DS.s(16)),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: DS.s(360)),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: EdgeInsets.only(top: floating != null ? artRoom : 0),
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    card,
                    if (floating != null)
                      Positioned(
                        top: -artRoom,
                        left: leftAlign ? DS.s(4) : null,
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: Art3D(asset: floating, size: 128, halo: 136, haloColor: (artDanger ? const Color(0xFFE0525C) : tone.haloBase).withValues(alpha: 0.18), shadowBlur: 7, shadowOffset: const Offset(5, 9), shadowAlpha: 0.3),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Centres a dialog in the room above the soft keyboard, so a field in it (report note) is never covered. The dialog
/// itself is built once; only this padding follows the keyboard.
class DialogKeyboardRoom extends StatelessWidget {
  const DialogKeyboardRoom({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: MediaQuery.removeViewInsets(context: context, removeBottom: true, child: child),
      );
}

class BusyOverlay3D extends StatelessWidget {
  const BusyOverlay3D({super.key, required this.tone, required this.message, this.art, this.progress, this.caption});

  final ListingTone tone;
  final String message;
  final String? art;
  final double? progress;
  final String? caption;

  static BorderRadius get radius => DS.br(CardRadius.hero);

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final card = Container(
      width: DS.s(280),
      padding: EdgeInsets.fromLTRB(DS.s(22), DS.s(84), DS.s(22), DS.s(24)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        boxShadow: [BoxShadow(color: Color(0x4D000000), offset: DS.shadowOffset(const Offset(0, 10)), blurRadius: DS.shadowBlur(30))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, height: 1.3)),
          if (p == null)
            Padding(padding: EdgeInsets.only(top: DS.s(8)), child: SizedBox(height: DS.s(30), child: _BusyDots(color: tone.g2)))
          else
            Padding(
              padding: EdgeInsets.only(top: DS.s(16)),
              child: SizedBox(
                width: DS.s(112),
                height: DS.s(112),
                child: CustomPaint(
                  painter: _RingPainter(progress: p.clamp(0, 1).toDouble(), color: tone.g2, track: tone.haloBase.withValues(alpha: 0.16)),
                  child: Center(
                    child: Text('${(p.clamp(0, 1) * 100).round()}%', textScaler: TextScaler.noScaling, style: Ink3D.text(24, FontWeight.w600, tone.text, height: 1)),
                  ),
                ),
              ),
            ),
          if (caption != null)
            Padding(
              padding: EdgeInsets.only(top: DS.s(12)),
              child: Text(caption!, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey)),
            ),
        ],
      ),
    );
    return AbsorbPointer(
      child: Semantics(
        liveRegion: true,
        container: true,
        child: ColoredBox(
          color: DesignColors.scrim,
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(DS.s(20), DS.s(80), DS.s(20), DS.s(20)),
              child: Material(
                type: MaterialType.transparency,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    card,
                    Positioned(
                      top: DS.s(-58),
                      child: ExcludeSemantics(
                        child: Art3D(asset: art ?? ListingArt.airplane, size: 124, halo: 124, haloColor: const Color(0x47FFFFFF), shadowBlur: 7, shadowOffset: const Offset(5, 9), shadowAlpha: 0.3),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BusyDots extends StatefulWidget {
  const _BusyDots({required this.color});

  final Color color;

  @override
  State<_BusyDots> createState() => _BusyDotsState();
}

class _BusyDotsState extends State<_BusyDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: DS.s(10),
              height: DS.s(10),
              margin: EdgeInsets.symmetric(horizontal: DS.s(4)),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.35 + 0.65 * (0.5 + 0.5 * math.sin((_c.value - i * 0.18) * 2 * math.pi))),
              ),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.progress, required this.color, required this.track});

  final double progress;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(DS.s(4));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = DS.s(8)
      ..color = track;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
    paint
      ..color = color
      ..strokeCap = StrokeCap.round;
    if (progress > 0) canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.color != color || old.track != track;
}

class MenuItem3D {
  const MenuItem3D({required this.label, required this.onTap, this.art, this.icon, this.danger = false, this.positive = false});

  final String label;
  final VoidCallback? onTap;
  final String? art;
  final IconData? icon;
  final bool danger;
  final bool positive;
}

class MenuPopup3D extends StatelessWidget {
  const MenuPopup3D({super.key, required this.items, this.width = 196});

  final List<MenuItem3D> items;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: DS.s(width),
        padding: EdgeInsets.symmetric(vertical: DS.s(6)),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: DS.br(CardRadius.card),
          boxShadow: [BoxShadow(color: Color(0x4D000000), offset: DS.shadowOffset(const Offset(0, 10)), blurRadius: DS.shadowBlur(28))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, color: Ink3D.line),
              _row(items[i]),
            ],
          ],
        ),
      ),
    );
  }

  static Widget _row(MenuItem3D item) {
    return Tap3D(
                onTap: item.onTap,
                child: Opacity(
                  opacity: item.onTap == null ? 0.45 : 1,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: DS.s(48)),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: DS.s(16), vertical: DS.s(8)),
                      child: Row(
                        children: [
                          if (item.art != null) ...[
                            Image.asset(item.art!, width: DS.s(30), height: DS.s(30), fit: BoxFit.contain),
                            SizedBox(width: DS.s(12)),
                          ] else if (item.icon != null) ...[
                            SizedBox(width: DS.s(30), height: DS.s(30), child: Icon(item.icon, size: DS.s(22), color: _ink(item))),
                            SizedBox(width: DS.s(12)),
                          ],
                          Expanded(child: Text(item.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(14.5, FontWeight.w600, _ink(item)))),
                        ],
                      ),
                    ),
                  ),
                ),
              );
  }

  static Color _ink(MenuItem3D item) => item.danger ? const Color(0xFFE0406F) : (item.positive ? const Color(0xFF2E7D32) : Ink3D.body);
}

// Opens under [anchor] (global rect of the menu button), kept inside the screen.
Future<void> showMenu3D(BuildContext context, {required Rect anchor, required List<MenuItem3D> items, double width = 196, bool coverAnchor = false}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: const Color(0x33141828),
    transitionDuration: const Duration(milliseconds: 120),
    pageBuilder: (ctx, _, _) {
      final wrapped = [
        for (final item in items)
          MenuItem3D(
            label: item.label,
            art: item.art,
            icon: item.icon,
            danger: item.danger,
            positive: item.positive,
            onTap: item.onTap == null
                ? null
                : () {
                    Navigator.of(ctx).pop();
                    item.onTap!();
                  },
          ),
      ];
      return CustomSingleChildLayout(
        delegate: _MenuLayout(anchor, MediaQuery.paddingOf(ctx), coverAnchor),
        child: MenuPopup3D(items: wrapped, width: width),
      );
    },
    transitionBuilder: (ctx, anim, _, child) => FadeTransition(opacity: anim, child: child),
  );
}

class _MenuLayout extends SingleChildLayoutDelegate {
  const _MenuLayout(this.anchor, this.inset, this.cover);

  final Rect anchor;
  final EdgeInsets inset;
  final bool cover;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints.loose(Size(constraints.maxWidth - DS.s(16), constraints.maxHeight - inset.vertical - DS.s(16)));

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = (anchor.right - child.width).clamp(DS.s(8), math.max(DS.s(8), size.width - child.width - DS.s(8))).toDouble();
    var y = cover ? anchor.top : anchor.bottom + DS.s(6);
    final maxY = size.height - inset.bottom - child.height - DS.s(8);
    if (y > maxY) y = math.max(inset.top + DS.s(8), anchor.top - child.height - DS.s(6));
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_MenuLayout old) => old.anchor != anchor || old.inset != inset || old.cover != cover;
}
