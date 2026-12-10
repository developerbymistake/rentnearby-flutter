import 'package:flutter/material.dart';

import '../social/a/profile/profile_look.dart';
import 'face_camera_overlay.dart';
import 'face_challenge.dart';

/// The small line-art head that acts out the asked step. It loops; with [still] it keeps one pose, and with reduced motion
/// it shows the end pose of the action as a still picture.
class FaceHeadHint extends StatefulWidget {
  const FaceHeadHint({
    super.key,
    required this.prompt,
    required this.height,
    this.still = false,
  });

  final FacePrompt prompt;
  final double height;

  /// The user is asked to hold: the head keeps the pose without moving.
  final bool still;

  @override
  State<FaceHeadHint> createState() => FaceHeadHintState();
}

class FaceHeadHintState extends State<FaceHeadHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController loop = AnimationController(
    vsync: this,
    duration: FaceCameraLook.headLoop,
  );
  bool _reduced = false;

  bool get _moving => !widget.still && !_reduced;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(FaceHeadHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prompt != widget.prompt) loop.value = 0;
    _sync();
  }

  void _sync() {
    if (!_moving) {
      loop.stop();
    } else if (!loop.isAnimating) {
      loop.repeat();
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: SizedBox(
        width: widget.height * FaceHeadPainter.size.aspectRatio,
        height: widget.height,
        child: CustomPaint(
          painter: FaceHeadPainter(
            prompt: widget.prompt,
            phase: _moving ? loop : null,
            // Holding keeps open eyes; a blink is not something to hold.
            rest: widget.still && widget.prompt == FacePrompt.blink ? 0 : 0.5,
          ),
        ),
      ),
    ),
  );
}

/// Drawn on the mock's 100 x 120 board. A loop is: straight, move, keep, back.
class FaceHeadPainter extends CustomPainter {
  FaceHeadPainter({required this.prompt, this.phase, this.rest = 0.5})
    : super(repaint: phase);

  static const Size size = Size(100, 120);

  static const double _earShift = 7;
  static const double _faceShift = 11;
  static const double _eyeOpen = 4.5;
  static const double _eyeShut = 0.6;

  final FacePrompt prompt;
  final Animation<double>? phase;

  /// The loop position shown when there is no [phase]; 0.5 is the end pose of the action.
  final double rest;

  double get t => phase?.value ?? rest;

  /// How far into the action the loop is at [t]: 0 straight, 1 fully there.
  static double amount(double t) => t < 0.2
      ? 0
      : t < 0.5
      ? (t - 0.2) / 0.3
      : t < 0.75
      ? 1
      : (1 - t) / 0.25;

  static double eyeRadius(double t) {
    final closed = t < 0.2
        ? 0.0
        : t < 0.5
        ? (t - 0.2) / 0.3
        : t < 0.75
        ? (0.75 - t) / 0.25
        : 0.0;
    return _eyeOpen - (_eyeOpen - _eyeShut) * closed;
  }

  /// Sideways shift of the eyes, nose and mouth on screen; the ears move the other way.
  double get faceDx =>
      FaceCameraLook.screenSide(prompt) * _faceShift * amount(t);

  @override
  void paint(Canvas canvas, Size box) {
    canvas.scale(box.width / size.width, box.height / size.height);
    final side = FaceCameraLook.screenSide(prompt);
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(50, 6)
        ..cubicTo(78, 6, 88, 28, 87, 50)
        ..cubicTo(86, 76, 68, 96, 50, 96)
        ..cubicTo(32, 96, 14, 76, 13, 50)
        ..cubicTo(12, 28, 22, 6, 50, 6),
      line,
    );

    canvas.save();
    canvas.translate(-side * _earShift * amount(t), 0);
    canvas.drawPath(
      Path()
        ..moveTo(13, 46)
        ..relativeQuadraticBezierTo(-9, 4, -1, 18)
        ..moveTo(87, 46)
        ..relativeQuadraticBezierTo(9, 4, 1, 18),
      line,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(faceDx, 0);
    final fill = Paint()..color = Colors.white;
    final ry = prompt == FacePrompt.blink ? eyeRadius(t) : _eyeOpen;
    for (final x in const [34.0, 66.0]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, 42), width: 9, height: ry * 2),
        fill,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(50, 45)
        ..relativeLineTo(side == 0 ? -3 : side * 7, 17)
        ..relativeLineTo(8, 0)
        ..moveTo(39, 76)
        ..relativeQuadraticBezierTo(11, 8, 22, 0),
      line,
    );
    canvas.restore();

    if (side == 0) return;
    // The curved arrow under the chin, pointing to the asked side.
    canvas.drawPath(
      Path()
        ..moveTo(50 - side * 16, 108)
        ..relativeQuadraticBezierTo(side * 16, 8, side * 32, 0)
        ..relativeLineTo(-side * 9, -4)
        ..moveTo(50 + side * 16, 108)
        ..relativeLineTo(-side * 6, 8),
      line
        ..color = ProfileLook.ringDone
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(FaceHeadPainter old) =>
      old.prompt != prompt || old.phase != phase || old.rest != rest;
}
