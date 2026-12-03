import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../tokens/design_scale.dart';
import '../tokens/home_tokens.dart';
import 'art_3d.dart';

/// Drawn mountain scene filling its box (destination and plan cards without a photo). A real photo wins.
class MountainScene extends StatelessWidget {
  const MountainScene({super.key, required this.palette, this.child});

  final MountainPalette palette;
  final Widget? child;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(painter: MountainScenePainter(palette), child: child ?? const SizedBox.expand()),
      );
}

class MountainScenePainter extends CustomPainter {
  const MountainScenePainter(this.palette);

  final MountainPalette palette;

  static const double _w = 360;
  static const double _h = 220;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final k = math.max(size.width / _w, size.height / _h);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate((size.width - _w * k) / 2, (size.height - _h * k) / 2);
    canvas.scale(k);
    const box = Rect.fromLTWH(0, 0, _w, _h);
    canvas.drawRect(box, Paint()..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, [palette.skyTop, palette.skyBottom]));
    canvas.drawCircle(Offset(palette.sunX, 58), 24, Paint()..color = MountainPalette.sun.withValues(alpha: 0.95));
    final far = Path()
      ..moveTo(0, 142)
      ..lineTo(58, 78)
      ..lineTo(96, 112)
      ..lineTo(150, 52)
      ..lineTo(214, 126)
      ..lineTo(262, 92)
      ..lineTo(360, 154)
      ..lineTo(_w, _h)
      ..lineTo(0, _h)
      ..close();
    canvas.drawPath(far, Paint()..color = palette.far);
    final snow = Path()
      ..addPolygon(const [Offset(150, 52), Offset(170, 75), Offset(158, 73), Offset(150, 84), Offset(142, 71), Offset(132, 74)], true)
      ..addPolygon(const [Offset(58, 78), Offset(72, 93), Offset(58, 90), Offset(46, 92)], true);
    canvas.drawPath(snow, Paint()..color = MountainPalette.snow);
    final mid = Path()
      ..moveTo(0, 168)
      ..cubicTo(60, 128, 120, 178, 190, 150)
      ..cubicTo(250, 126, 310, 170, 360, 142)
      ..lineTo(_w, _h)
      ..lineTo(0, _h)
      ..close();
    canvas.drawPath(mid, Paint()..color = palette.mid);
    final near = Path()
      ..moveTo(0, 198)
      ..cubicTo(80, 170, 150, 214, 230, 188)
      ..cubicTo(290, 170, 330, 192, 360, 182)
      ..lineTo(_w, _h)
      ..lineTo(0, _h)
      ..close();
    canvas.drawPath(near, Paint()..color = palette.near);
    canvas.restore();
  }

  @override
  bool shouldRepaint(MountainScenePainter old) => old.palette != palette;
}

class BrightPersonFill extends StatelessWidget {
  const BrightPersonFill({super.key, required this.seed, required this.initial, this.initialSize = 46});

  final String seed;
  final String initial;
  final double initialSize;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: BrightCard.of(seed).gradient),
        child: Center(
          child: ExcludeSemantics(
            child: Text(
              initial,
              maxLines: 1,
              textScaler: TextScaler.noScaling,
              style: Ink3D.text(initialSize, FontWeight.w700, BrightCard.initialInk, letterSpacing: 0),
            ),
          ),
        ),
      );
}

/// A generic drawn person, blurred, for locked cards: no photo and no identity. Fills its box over the card colour.
class BlurredPersonFigure extends StatelessWidget {
  const BlurredPersonFigure({super.key, this.sigma = 9});

  final double sigma;

  @override
  Widget build(BuildContext context) => ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: DS.s(sigma), sigmaY: DS.s(sigma), tileMode: TileMode.decal),
        child: const CustomPaint(painter: _PersonShapePainter(), child: SizedBox.expand()),
      );
}

class _PersonShapePainter extends CustomPainter {
  const _PersonShapePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.width, size.height / 1.36);
    final cx = size.width / 2;
    final head = Rect.fromLTWH(cx - u * 0.2375, u * 0.27, u * 0.475, u * 0.54);
    canvas.drawOval(head.shift(Offset(0, -u * 0.074)).inflate(u * 0.025), Paint()..color = BrightCard.hair);
    canvas.drawOval(head, Paint()..color = BrightCard.skin);
    final r = Radius.circular(u * 0.45);
    canvas.drawRRect(
      RRect.fromRectAndCorners(Rect.fromLTRB(cx - u * 0.485, u * 0.87, cx + u * 0.485, math.max(size.height, u * 1.69)), topLeft: r, topRight: r),
      Paint()..color = BrightCard.shoulders,
    );
  }

  @override
  bool shouldRepaint(_PersonShapePainter old) => false;
}
