import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/design.dart';
import 'face_camera_overlay.dart';
import 'face_capture.dart';
import 'face_challenge.dart';
import 'face_head_hint.dart';
import 'face_strings.dart';
import 'face_tuning.dart';

/// The live camera: head-shaped guide, step prompt, an acted-out hint, 4-part progress, one problem line and a step timer.
/// Owns the capture session it is given and closes the camera when it goes away or the app is paused.
class FaceCameraScreen extends StatefulWidget {
  const FaceCameraScreen({
    super.key,
    required this.capture,
    required this.onOutcome,
    required this.onClose,
    this.haptic = HapticFeedback.lightImpact,
  });

  final FaceCaptureSession capture;
  final void Function(FaceCaptureOutcome outcome) onOutcome;
  final VoidCallback onClose;

  /// One light tap for every picture taken.
  final Future<void> Function() haptic;

  static const Key ringKey = ValueKey('face_ring');
  static const Key promptKey = ValueKey('face_prompt');
  static const Key problemKey = ValueKey('face_problem');
  static const Key timerKey = ValueKey('face_timer');
  static const Key countKey = ValueKey('face_blink_count');
  static const Key tickKey = ValueKey('face_tick');
  static const Key loadingKey = ValueKey('face_camera_loading');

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
    FaceProblem.close => FaceStrings.problemClose,
    FaceProblem.several => FaceStrings.problemSeveral,
    FaceProblem.outside => FaceStrings.problemFace,
  };

  static String problemArt(FaceProblem p) => switch (p) {
    FaceProblem.dark || FaceProblem.bright => ListingArt.bulb,
    FaceProblem.face ||
    FaceProblem.far ||
    FaceProblem.close ||
    FaceProblem.several ||
    FaceProblem.outside => ListingArt.camera,
  };

  @override
  State<FaceCameraScreen> createState() => _FaceCameraScreenState();
}

class _FaceCameraScreenState extends State<FaceCameraScreen>
    with WidgetsBindingObserver {
  late final FaceCaptureSession _capture = widget.capture;
  bool _ended = false;
  int _captured = 0;

  /// Made once, at the first reading (the camera is running then), so later cues never rebuild it.
  Widget? _preview;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _capture.cue.addListener(_onCue);
    unawaited(_run());
  }

  void _onCue() {
    final cue = _capture.cue.value;
    if (cue == null) return;
    if (cue.captured > _captured) {
      _captured = cue.captured;
      unawaited(widget.haptic());
    }
    if (_preview == null) {
      setState(
        () => _preview = RepaintBoundary(child: _capture.source.buildPreview()),
      );
    }
  }

  Future<void> _run() async {
    final outcome = await _capture.run();
    if (!mounted || _ended) return;
    _ended = true;
    widget.onOutcome(outcome);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _capture.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _capture.cue.removeListener(_onCue);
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
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: LayoutBuilder(
          builder: (context, box) {
            // Never under the prompt chip, which ends about 140 below the top inset, lower with large text.
            final font = DS.f(18);
            final grown =
                (MediaQuery.textScalerOf(context).scale(font) - font) *
                FaceCameraLook.promptLineHeight;
            final guide = FaceGuide.of(
              Size(box.maxWidth, box.maxHeight),
              minTop: top + DS.s(140) + math.max(0, grown),
            );
            _capture.setGuide(guide);
            return Stack(
              fit: StackFit.expand,
              children: [
                if (_preview != null) Positioned.fill(child: _preview!),
                Positioned.fill(
                  child: IgnorePointer(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: FaceDimPainter(
                          guide.rect,
                          FaceCameraScreen.backdrop,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ValueListenableBuilder<FaceCue?>(
                    valueListenable: _capture.cue,
                    builder: (context, cue, _) => _cueLayer(guide, top, cue),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cueLayer(FaceGuide guide, double top, FaceCue? cue) {
    final rect = guide.rect;
    final done = cue?.state == FaceCueState.captured;
    final tick = DS.s(FaceCameraLook.tickRadius);
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(child: ExcludeSemantics(child: _outline(rect, cue))),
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
                    count: FaceCue.captureTotal,
                    index: math.min(
                      cue?.captured ?? 0,
                      FaceCue.captureTotal - 1,
                    ),
                  ),
                ),
                SizedBox(
                  width: DS.s(OnbLook.headerSide) + HeaderButton3D.size,
                ),
              ],
            ),
          ),
        ),
        if (cue == null)
          Positioned.fromRect(
            rect: rect,
            child: const Center(
              child: CircularProgressIndicator(
                key: FaceCameraScreen.loadingKey,
                color: Colors.white,
              ),
            ),
          )
        else ...[
          Positioned(
            left: DS.s(24),
            right: DS.s(24),
            top: top + DS.s(86),
            child: Center(child: _prompt(cue)),
          ),
          if (done)
            Positioned(
              key: FaceCameraScreen.tickKey,
              left: rect.center.dx - tick,
              top: rect.center.dy - tick,
              width: tick * 2,
              height: tick * 2,
              child: const ExcludeSemantics(
                child: CustomPaint(painter: FaceTickPainter()),
              ),
            )
          else ...[
            _below(guide, cue),
            Positioned(
              left: 0,
              right: 0,
              bottom: _timerBottom(guide.view.height),
              child: Center(
                child: _Timer(
                  fraction: cue.fraction,
                  seconds: cue.secondsLeft,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  double _timerBottom(double height) => height >= FaceCameraLook.shortHeight
      ? DS.s(FaceCameraLook.timerBottom)
      : math.max(
          MediaQuery.viewPaddingOf(context).bottom +
              DS.s(FaceCameraLook.shortTimerClear),
          DS.s(FaceCameraLook.shortTimerBottom),
        );

  Widget _outline(Rect rect, FaceCue? cue) {
    final done = cue?.state == FaceCueState.captured;
    return TweenAnimationBuilder<double>(
      // A new step starts its own arc; it never runs back from the last one.
      key: ValueKey(cue?.prompt),
      tween: Tween<double>(end: cue?.turnProgress ?? 0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : FaceCameraLook.turnTween,
      builder: (context, progress, _) => CustomPaint(
        key: FaceCameraScreen.ringKey,
        painter: FaceOutlinePainter(
          rect: rect,
          done: done,
          side: cue == null ? 0 : FaceCameraLook.screenSide(cue.prompt),
          progress: progress,
        ),
      ),
    );
  }

  Widget _prompt(FaceCue cue) => Container(
    padding: DS.sym(h: 22, v: 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: DS.circular(26),
      boxShadow: DS.shadows(Ink3D.whiteBtn),
    ),
    child: Semantics(
      liveRegion: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          cue.state == FaceCueState.holdStill
              ? FaceStrings.holdStill
              : FaceCameraScreen.promptText(cue.prompt),
          key: FaceCameraScreen.promptKey,
          maxLines: 1,
          style: Ink3D.text(18, FontWeight.w700, Ink3D.title, letterSpacing: 0),
        ),
      ),
    ),
  );

  /// Under the outline: the one problem line, or else the acting head; the blink count below either.
  Widget _below(FaceGuide guide, FaceCue cue) {
    final rect = guide.rect;
    final blink = cue.prompt == FacePrompt.blink;
    final problem = cue.problem;
    final gap = DS.s(
      problem == null || guide.view.height < FaceCameraLook.shortHeight
          ? FaceCameraLook.headGap
          : FaceCameraLook.hintGap,
    );
    final timerTop =
        guide.view.height -
        _timerBottom(guide.view.height) -
        DS.s(FaceCameraLook.timerSize);
    final room =
        timerTop -
        rect.bottom -
        2 * DS.s(FaceCameraLook.headGap) -
        (blink ? DS.s(FaceCameraLook.counterRoom) : 0);
    final head = math.max(
      0.0,
      math.min(
        rect.width *
            FaceCameraLook.headWidth *
            FaceHeadPainter.size.height /
            FaceHeadPainter.size.width,
        room,
      ),
    );
    final lines = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (problem != null)
          _problem(problem)
        else
          FaceHeadHint(
            prompt: cue.prompt,
            height: head,
            still: cue.state == FaceCueState.holdStill,
          ),
        if (blink) ...[
          Gap.v(4),
          Semantics(
            liveRegion: true,
            child: Text(
              FaceStrings.blinkCount(cue.blinks, FaceTuning.blinksNeeded),
              key: FaceCameraScreen.countKey,
              style: Ink3D.text(
                18,
                FontWeight.w700,
                Colors.white,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
      ],
    );
    // Bounded by the timer: on a very tight screen the lines shrink instead of running into it.
    return Positioned(
      left: DS.s(24),
      right: DS.s(24),
      top: rect.bottom + gap,
      height: math.max(0, timerTop - rect.bottom - gap),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: SizedBox(width: guide.view.width - 2 * DS.s(24), child: lines),
      ),
    );
  }

  Widget _problem(FaceProblem problem) => Semantics(
    liveRegion: true,
    container: true,
    child: Container(
      padding: DS.sym(h: 16, v: 9),
      decoration: BoxDecoration(
        // The app's soft warning colour made solid, so it reads on the dark camera.
        color: Color.alphaBlend(DesignColors.warningSoft, Colors.white),
        borderRadius: DS.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Art3D(
              asset: FaceCameraScreen.problemArt(problem),
              size: 22,
              shadowBlur: 3,
              shadowOffset: const Offset(1, 2),
            ),
          ),
          Gap.h(8),
          Flexible(
            child: Text(
              FaceCameraScreen.problemText(problem),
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
  );
}

class _Timer extends StatelessWidget {
  const _Timer({required this.fraction, required this.seconds});

  final double fraction;
  final int seconds;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      key: FaceCameraScreen.timerKey,
      width: DS.s(FaceCameraLook.timerSize),
      height: DS.s(FaceCameraLook.timerSize),
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: DS.s(FaceCameraLook.timerSize),
            height: DS.s(FaceCameraLook.timerSize),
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
