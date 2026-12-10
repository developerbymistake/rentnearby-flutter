import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../social/a/profile/profile_look.dart';
import 'face_capture.dart';
import 'face_challenge.dart';
import 'face_strings.dart';

/// The live camera: circle guide, step prompt, step dots, ring that turns green per passed step, problem line and a step timer.
/// Owns the capture session it is given and closes the camera when it goes away or the app is paused.
class FaceCameraScreen extends StatefulWidget {
  const FaceCameraScreen({
    super.key,
    required this.capture,
    required this.onOutcome,
    required this.onClose,
  });

  final FaceCaptureSession capture;
  final void Function(FaceCaptureOutcome outcome) onOutcome;
  final VoidCallback onClose;

  static const Key ringKey = ValueKey('face_ring');
  static const Key promptKey = ValueKey('face_prompt');
  static const Key problemKey = ValueKey('face_problem');
  static const Key timerKey = ValueKey('face_timer');

  static const Color backdrop = Color(
    0xFF0F1118,
  ); // camera backdrop behind the preview, only here

  static String promptText(FacePrompt p) => switch (p) {
    FacePrompt.lookStraight => FaceStrings.lookStraight,
    FacePrompt.blink => FaceStrings.blink,
    FacePrompt.turnLeft => FaceStrings.turnLeft,
    FacePrompt.turnRight => FaceStrings.turnRight,
  };

  static String problemText(FaceProblem p) => switch (p) {
    FaceProblem.face => FaceStrings.problemFace,
    FaceProblem.dark => FaceStrings.problemDark,
    FaceProblem.bright => FaceStrings.problemBright,
    FaceProblem.far => FaceStrings.problemFar,
  };

  @override
  State<FaceCameraScreen> createState() => _FaceCameraScreenState();
}

class _FaceCameraScreenState extends State<FaceCameraScreen>
    with WidgetsBindingObserver {
  late final FaceCaptureSession _capture = widget.capture;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_run());
  }

  Future<void> _run() async {
    final outcome = await _capture.run();
    if (!mounted || _ended) return;
    _ended = true;
    widget.onOutcome(outcome);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden)
      _capture.cancel();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ended = true;
    _capture.cancel();
    unawaited(_capture.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: FaceCameraScreen.backdrop,
      body: LayoutBuilder(
        builder: (context, box) {
          final diameter = box.maxWidth * 0.85;
          final cx = box.maxWidth / 2;
          // Never under the prompt chip, which ends about 140 below the top inset.
          final cy = math.max(
            box.maxHeight * 0.41,
            top + DS.s(140) + diameter / 2,
          );
          return ValueListenableBuilder<FaceCue?>(
            valueListenable: _capture.cue,
            builder: (context, cue, _) => Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(child: _capture.source.buildPreview()),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _HolePainter(Offset(cx, cy), diameter / 2),
                    ),
                  ),
                ),
                Positioned(
                  left: cx - diameter / 2,
                  top: cy - diameter / 2,
                  child: IgnorePointer(
                    child: Container(
                      key: FaceCameraScreen.ringKey,
                      width: diameter,
                      height: diameter,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: cue?.ringGreen == true
                              ? ProfileLook.ringDone
                              : Colors.white,
                          width: DS.s(4),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: DS.s(OnbLook.headerSide),
                  right: DS.s(OnbLook.headerSide),
                  top: top + DS.s(OnbLook.headerGap),
                  child: SizedBox(
                    height: HeaderButton3D.size,
                    child: Row(
                      children: [
                        OnbHeaderButton(
                          icon: Icons.close_rounded,
                          label: FaceStrings.closeLabel,
                          onTap: widget.onClose,
                        ),
                        SizedBox(width: DS.s(OnbLook.headerSide)),
                        Expanded(
                          child: OnbProgressBar(
                            count: 2,
                            index: cue?.stepIndex ?? 0,
                          ),
                        ),
                        SizedBox(
                          width: DS.s(OnbLook.headerSide) + HeaderButton3D.size,
                        ),
                      ],
                    ),
                  ),
                ),
                if (cue != null) ...[
                  Positioned(
                    left: 0,
                    right: 0,
                    top: top + DS.s(86),
                    child: Center(
                      child: Container(
                        padding: DS.sym(h: 22, v: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: DS.circular(26),
                          boxShadow: DS.shadows(Ink3D.whiteBtn),
                        ),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            FaceCameraScreen.promptText(cue.prompt),
                            key: FaceCameraScreen.promptKey,
                            style: Ink3D.text(
                              18,
                              FontWeight.w700,
                              Ink3D.title,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (cue.problem != null)
                    Positioned(
                      left: DS.s(24),
                      right: DS.s(24),
                      top: cy + diameter / 2 + DS.s(22),
                      child: Center(
                        child: Container(
                          padding: DS.sym(h: 16, v: 9),
                          decoration: BoxDecoration(
                            color: DesignColors.warningSoft,
                            borderRadius: DS.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.wb_twilight_rounded,
                                size: DS.s(18),
                                color: DesignColors.warnDeep,
                              ),
                              Gap.h(8),
                              Flexible(
                                child: Text(
                                  FaceCameraScreen.problemText(cue.problem!),
                                  key: FaceCameraScreen.problemKey,
                                  style: Ink3D.text(
                                    13.5,
                                    FontWeight.w600,
                                    DesignColors.warnDeep,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: DS.s(70),
                    child: Center(
                      child: _Timer(
                        fraction: cue.fraction,
                        seconds: cue.secondsLeft,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Timer extends StatelessWidget {
  const _Timer({required this.fraction, required this.seconds});

  final double fraction;
  final int seconds;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      key: FaceCameraScreen.timerKey,
      width: DS.s(64),
      height: DS.s(64),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: DS.s(64),
            height: DS.s(64),
            child: CircularProgressIndicator(
              value: fraction.clamp(0, 1),
              strokeWidth: DS.s(5),
              strokeCap: StrokeCap.round,
              color: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: Alpha.v25),
            ),
          ),
          Text(
            '$seconds',
            style: Ink3D.text(
              18,
              FontWeight.w700,
              Colors.white,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    ),
  );
}

class _HolePainter extends CustomPainter {
  const _HolePainter(this.center, this.radius);

  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
    );
    canvas.drawPath(
      path,
      Paint()..color = FaceCameraScreen.backdrop.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(_HolePainter old) =>
      old.center != center || old.radius != radius;
}
