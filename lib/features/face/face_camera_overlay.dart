import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../social/a/profile/profile_look.dart';
import 'face_challenge.dart';
import 'face_tuning.dart';

/// Sizes and times of the camera overlay. None is measured on a phone.
abstract final class FaceCameraLook {
  // Read from face_camera_mock.html (drawn at the approved 0.9 scale).
  static const double dimAlpha = 0.8;
  static const double outlineWidth = 4;
  static const double arcWidth = 5;
  static const double chevronHalfWidth = 10;
  static const double chevronHalfHeight = 18;
  static const double tickRadius = 38;
  static const double timerSize = 64;
  static const double timerBottom = 70;

  /// Head hint width as a part of the outline width (96 of 244).
  static const double headWidth = 0.394;
  static const double headGap = 8;
  static const double hintGap = 22;
  static const Duration headLoop = Duration(milliseconds: 2400);

  // Chosen here; not in the mock.
  /// Chevron centre below the outline top, as a part of the outline height.
  static const double chevronDrop = 0.12;

  /// Room kept for the blink counter under the head.
  static const double counterRoom = 30;

  /// Below [shortHeight] the timer sits lower, so the head, hint and counter fit above it.
  static const double shortHeight = 700;
  static const double shortTimerBottom = 34;
  static const double shortTimerClear = 8;

  /// Line height of the prompt text, to move the outline down when large text grows the chip.
  static const double promptLineHeight = 1.5;
  static const Duration turnTween = Duration(milliseconds: 150);

  /// Screen side of an asked head turn: -1 left, 1 right, 0 no turn. In a mirrored preview the user's left is the screen's left.
  static int screenSide(
    FacePrompt p, {
    bool mirrored = FaceTuning.previewMirrored,
  }) {
    final side = switch (p) {
      FacePrompt.turnLeft => -1,
      FacePrompt.turnRight => 1,
      FacePrompt.lookStraight || FacePrompt.blink => 0,
    };
    return mirrored ? side : -side;
  }
}

/// The head-shaped outline inside [r]. It starts at the top and runs clockwise.
Path faceOutlinePath(Rect r) {
  double x(double u) => r.left + u * r.width;
  double y(double v) => r.top + v * r.height;
  return Path()
    ..moveTo(x(0.5), y(0))
    ..cubicTo(x(0.91), y(0), x(1), y(0.232), x(1), y(0.445))
    ..cubicTo(x(1), y(0.729), x(0.738), y(1), x(0.5), y(1))
    ..cubicTo(x(0.262), y(1), x(0), y(0.729), x(0), y(0.445))
    ..cubicTo(x(0), y(0.232), x(0.09), y(0), x(0.5), y(0))
    ..close();
}

/// Everything outside the outline, darkened.
class FaceDimPainter extends CustomPainter {
  const FaceDimPainter(this.rect, this.color);

  final Rect rect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      faceOutlinePath(rect),
    );
    canvas.drawPath(
      path,
      Paint()..color = color.withValues(alpha: FaceCameraLook.dimAlpha),
    );
  }

  @override
  bool shouldRepaint(FaceDimPainter old) =>
      old.rect != rect || old.color != color;
}

/// The outline (white, green once a picture is taken) with the live turn progress and its direction.
class FaceOutlinePainter extends CustomPainter {
  const FaceOutlinePainter({
    required this.rect,
    required this.done,
    this.side = 0,
    this.progress = 0,
  });

  final Rect rect;
  final bool done;

  /// -1 left, 1 right, 0 no turn asked.
  final int side;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      faceOutlinePath(rect),
      line
        ..color = done ? ProfileLook.ringDone : Colors.white
        ..strokeWidth = DS.s(FaceCameraLook.outlineWidth),
    );
    if (side == 0 || done) return;
    if (progress > 0) {
      // Drawn on the outline itself: a wider ring would run under the prompt.
      final metric = faceOutlinePath(rect).computeMetrics().first;
      final length = metric.length / 2 * progress.clamp(0, 1);
      canvas.drawPath(
        side > 0
            ? metric.extractPath(0, length)
            : metric.extractPath(metric.length - length, metric.length),
        line
          ..color = ProfileLook.ringDone
          ..strokeWidth = DS.s(FaceCameraLook.arcWidth),
      );
    }
    final c = Offset(
      rect.center.dx,
      rect.top + rect.height * FaceCameraLook.chevronDrop,
    );
    final w = DS.s(FaceCameraLook.chevronHalfWidth) * side;
    final h = DS.s(FaceCameraLook.chevronHalfHeight);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - w, c.dy - h)
        ..lineTo(c.dx + w, c.dy)
        ..lineTo(c.dx - w, c.dy + h),
      line
        ..color = Colors.white
        ..strokeWidth = DS.s(7),
    );
  }

  @override
  bool shouldRepaint(FaceOutlinePainter old) =>
      old.rect != rect ||
      old.done != done ||
      old.side != side ||
      old.progress != progress;
}

/// Green disc with a white tick, shown only once a picture really was taken.
class FaceTickPainter extends CustomPainter {
  const FaceTickPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final k = size.width / 68;
    canvas.drawCircle(c, size.width / 2, Paint()..color = ProfileLook.ringDone);
    canvas.drawPath(
      Path()
        ..moveTo(c.dx - 15 * k, c.dy)
        ..lineTo(c.dx - 5 * k, c.dy + 11 * k)
        ..lineTo(c.dx + 15 * k, c.dy - 11 * k),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(FaceTickPainter old) => false;
}
