import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/design.dart';

class PinHowToHost extends StatefulWidget {
  const PinHowToHost({super.key, required this.line, required this.tone});

  final String line;
  final ListingTone tone;

  @visibleForTesting
  static bool disabled = false;

  @override
  State<PinHowToHost> createState() => _PinHowToHostState();
}

/// Open on every mount of the pin page until OK; the page's back handler checks [PinHowTo.isOpen] and stays out.
class _PinHowToHostState extends State<PinHowToHost> {
  bool _open = !PinHowToHost.disabled;

  void _close() => setState(() => _open = false);

  @override
  Widget build(BuildContext context) => _open
      ? PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _close();
          },
          child: PinHowTo(line: widget.line, tone: widget.tone, onClose: _close),
        )
      : const SizedBox.shrink();
}

class PinHowTo extends StatefulWidget {
  const PinHowTo({super.key, required this.line, required this.tone, required this.onClose});

  final String line;
  final ListingTone tone;
  final VoidCallback onClose;

  static const String title = 'Pin the exact location';
  static const String ok = 'OK';
  static const Duration loop = Duration(milliseconds: 2400);

  static const double stillFrame = 0.7;

  static int _mounted = 0;

  static bool get isOpen => _mounted > 0;

  @override
  State<PinHowTo> createState() => PinHowToState();
}

class PinHowToState extends State<PinHowTo> with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(vsync: this, duration: PinHowTo.loop);

  @override
  void initState() {
    super.initState();
    PinHowTo._mounted++;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      controller.stop();
      controller.value = PinHowTo.stillFrame;
    } else if (!controller.isAnimating) {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    PinHowTo._mounted--;
    controller.dispose();
    super.dispose();
  }

  static double _span(double t, double from, double to, [Curve curve = Curves.easeInOut]) => curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

  Widget _demo() => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final target = Offset(size.width * 0.46, size.height * 0.58);
        final rest = Offset(size.width * 0.74, size.height * 0.70);
        final hand = DS.s(60);
        final pinW = DS.s(40), pinH = DS.s(52);
        return AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final t = controller.value;
            final go = _span(t, 0.05, 0.36) - _span(t, 0.56, 0.78);
            final tip = Offset.lerp(rest, target, go)!;
            final press = math.sin(math.pi * _span(t, 0.36, 0.48, Curves.linear));
            final ripple = _span(t, 0.42, 0.72, Curves.easeOut);
            final drop = _span(t, 0.48, 0.64, Curves.bounceOut);
            final shown = _span(t, 0.48, 0.54) * (1 - _span(t, 0.90, 0.98));
            return Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                if (ripple > 0 && ripple < 1)
                  for (final k in const [1.0, 0.55])
                    Positioned(
                      left: target.dx - DS.s(36) * ripple * k,
                      top: target.dy - DS.s(36) * ripple * k,
                      width: DS.s(72) * ripple * k,
                      height: DS.s(72) * ripple * k,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.tone.g2.withValues(alpha: Alpha.v18 * (Alpha.full - ripple)),
                          border: Border.all(color: widget.tone.g2.withValues(alpha: Alpha.full - ripple), width: DS.s(2)),
                        ),
                      ),
                    ),
                if (shown > 0)
                  Positioned(
                    left: target.dx - pinW / 2,
                    top: target.dy - pinH - DS.s(30) * (1 - drop),
                    width: pinW,
                    height: pinH,
                    child: Opacity(opacity: shown, child: const CustomPaint(painter: _PinArt())),
                  ),
                Positioned(
                  left: tip.dx - hand * 0.40,
                  top: tip.dy - hand * 0.08,
                  child: Transform.scale(
                    scale: 1 - 0.14 * press,
                    alignment: const Alignment(-0.2, -0.84),
                    child: Icon(Icons.touch_app_rounded, size: hand, color: Ink3D.title, shadows: const [Shadow(color: Colors.white, blurRadius: 6)]),
                  ),
                ),
              ],
            );
          },
        );
      });

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: Colors.black.withValues(alpha: Alpha.v55),
          child: Center(
            child: Padding(
              padding: DS.sym(h: 32),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 360),
                padding: DS.all(20),
                decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(28)),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(header: true, child: Text(PinHowTo.title, textAlign: TextAlign.center, style: OnbLook.titleStyle(21))),
                      Gap.v(14),
                      ExcludeSemantics(
                        child: ClipRRect(
                          borderRadius: DS.circular(20),
                          child: SizedBox(height: DS.s(220), child: CustomPaint(painter: const _CartoonMap(), child: _demo())),
                        ),
                      ),
                      Gap.v(14),
                      Text(widget.line, textAlign: TextAlign.center, style: OnbLook.subStyle),
                      Gap.v(18),
                      GradientPillButton(tone: widget.tone, label: PinHowTo.ok, height: FlowLook.ctaHeight, onTap: widget.onClose),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _CartoonMap extends CustomPainter {
  const _CartoonMap();

  @override
  void paint(Canvas canvas, Size size) {
    Offset p(double x, double y) => Offset(size.width * x, size.height * y);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFEFF1E8));
    final block = Paint()..color = const Color(0xFFE2E2DA);
    for (final r in const [
      Rect.fromLTWH(0.40, 0.07, 0.13, 0.13),
      Rect.fromLTWH(0.56, 0.07, 0.09, 0.13),
      Rect.fromLTWH(0.08, 0.50, 0.14, 0.12),
      Rect.fromLTWH(0.08, 0.66, 0.14, 0.12),
      Rect.fromLTWH(0.60, 0.78, 0.10, 0.13),
      Rect.fromLTWH(0.74, 0.78, 0.14, 0.13),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left * size.width, r.top * size.height, r.width * size.width, r.height * size.height), const Radius.circular(4)), block);
    }
    final park = Paint()..color = const Color(0xFFCDE7BF);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromPoints(p(0.05, 0.08), p(0.30, 0.36)), const Radius.circular(16)), park);
    final tree = Paint()..color = const Color(0xFFAED49C);
    for (final c in [p(0.11, 0.16), p(0.22, 0.22), p(0.13, 0.29)]) {
      canvas.drawCircle(c, 6, tree);
    }
    final water = Path()
      ..moveTo(size.width * 0.72, 0)
      ..cubicTo(size.width * 0.66, size.height * 0.22, size.width * 0.96, size.height * 0.28, size.width * 0.82, size.height * 0.52)
      ..cubicTo(size.width * 0.76, size.height * 0.66, size.width * 0.92, size.height * 0.74, size.width, size.height * 0.66)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(water, Paint()..color = const Color(0xFFBFDDF2));
    final roads = <Path>[
      Path()
        ..moveTo(0, size.height * 0.43)
        ..cubicTo(size.width * 0.30, size.height * 0.40, size.width * 0.55, size.height * 0.52, size.width, size.height * 0.88),
      Path()
        ..moveTo(size.width * 0.34, 0)
        ..cubicTo(size.width * 0.34, size.height * 0.40, size.width * 0.24, size.height * 0.70, size.width * 0.30, size.height),
      Path()
        ..moveTo(size.width * 0.29, size.height * 0.74)
        ..lineTo(size.width * 0.72, size.height * 0.68),
      Path()
        ..moveTo(size.width * 0.34, size.height * 0.26)
        ..lineTo(size.width * 0.72, size.height * 0.30),
    ];
    for (final (w, c) in const [(11.0, Color(0xFFD9DBD0)), (8.0, Colors.white)]) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w
        ..color = c;
      for (final road in roads) {
        canvas.drawPath(road, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_CartoonMap oldDelegate) => false;
}

class _PinArt extends CustomPainter {
  const _PinArt();

  @override
  void paint(Canvas canvas, Size size) {
    const double w = 40, h = 52, cx = w / 2, cy = 18, r = 16;
    canvas.scale(size.width / w, size.height / h);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(cx, h - 2), width: 14, height: 5),
      Paint()
        ..color = UtilTokens.pinShadow.withValues(alpha: UtilTokens.pinShadowAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    final path = Path()
      ..addOval(Rect.fromCircle(center: const Offset(cx, cy), radius: r))
      ..moveTo(cx - 8, cy + r - 4)
      ..quadraticBezierTo(cx - 5, h - 6, cx, h)
      ..quadraticBezierTo(cx + 5, h - 6, cx + 8, cy + r - 4)
      ..close();
    canvas.drawPath(path, Paint()..color = UtilTokens.pinBody);
    canvas.drawCircle(const Offset(cx, cy), 6.5, Paint()..color = UtilTokens.pinDot);
  }

  @override
  bool shouldRepaint(_PinArt oldDelegate) => false;
}
