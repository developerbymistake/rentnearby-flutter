import 'package:bakhli/features/face/face_camera_overlay.dart';
import 'package:bakhli/features/face/face_camera_screen.dart';
import 'package:bakhli/features/face/face_capture.dart';
import 'package:bakhli/features/face/face_challenge.dart';
import 'package:bakhli/features/face/face_head_hint.dart';
import 'package:bakhli/features/face/face_models.dart';
import 'package:bakhli/features/face/face_result_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/buddy_render.dart';
import '../../support/real_phone.dart';
import '../social/shared/social_test_support.dart';
import 'face_capture_test.dart' show FakeSource;

const _sizes = {'360x780': Size(360, 780), '320x640': Size(320, 640)};

/// A grey room with a drawn face, so chip, outline and timer contrast can be judged.
class _FaceSource extends FakeSource {
  _FaceSource(this.dim);

  final bool dim;

  @override
  Widget buildPreview() => CustomPaint(painter: _FacePainter(dim));
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.dim);

  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Color(dim ? 0xFF141722 : 0xFF6D7488),
    );
    if (dim) return;
    final c = Offset(size.width / 2, size.height * 0.42);
    final k = size.width / 360;
    canvas.drawOval(
      Rect.fromCenter(center: c, width: 136 * k, height: 176 * k),
      Paint()..color = const Color(0xFFC99D80),
    );
    final dark = Paint()..color = const Color(0xFF2C2522);
    for (final dx in [-24.0, 24.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: c.translate(dx * k, -10 * k),
          width: 16 * k,
          height: 10 * k,
        ),
        dark,
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) => false;
}

FaceCue _cue(
  FacePrompt prompt, {
  FaceCueState state = FaceCueState.doing,
  FaceProblem? problem,
  double turn = 0,
  int blinks = 0,
  int captured = 0,
  int seconds = 8,
}) => FaceCue(
  prompt: prompt,
  stepIndex: 0,
  secondsLeft: seconds,
  fraction: seconds / 10,
  state: state,
  turnProgress: turn,
  blinks: blinks,
  captured: captured,
  problem: problem,
);

final Map<String, FaceCue?> _states = {
  '00_loading': null,
  'a_straight': _cue(FacePrompt.lookStraight, seconds: 10),
  'b_left': _cue(FacePrompt.turnLeft, captured: 1),
  'c_right': _cue(FacePrompt.turnRight, captured: 1),
  'd_blink': _cue(FacePrompt.blink, captured: 2, seconds: 7),
  '02_dark': _cue(FacePrompt.lookStraight, problem: FaceProblem.dark),
  '03_far': _cue(FacePrompt.lookStraight, problem: FaceProblem.far),
  '04_close': _cue(FacePrompt.lookStraight, problem: FaceProblem.close),
  '05_outside': _cue(FacePrompt.lookStraight, problem: FaceProblem.outside),
  '06_several': _cue(FacePrompt.lookStraight, problem: FaceProblem.several),
  '06b_bright_blink': _cue(
    FacePrompt.blink,
    problem: FaceProblem.bright,
    blinks: 1,
    captured: 2,
  ),
  '07_turning_left': _cue(FacePrompt.turnLeft, turn: 0.55, captured: 1),
  '07b_turning_right': _cue(FacePrompt.turnRight, turn: 0.55, captured: 1),
  '08_hold': _cue(
    FacePrompt.turnLeft,
    state: FaceCueState.holdStill,
    turn: 1,
    captured: 1,
    seconds: 6,
  ),
  '09_captured': _cue(
    FacePrompt.lookStraight,
    state: FaceCueState.captured,
    captured: 2,
  ),
  '10_blink_count': _cue(FacePrompt.blink, blinks: 1, captured: 2, seconds: 7),
};

/// Nothing under the outline may run into the timer.
void _clearOfTimer(WidgetTester t, String state) {
  final timer = find.byKey(FaceCameraScreen.timerKey);
  if (timer.evaluate().isEmpty) return;
  for (final f in [
    find.byType(FaceHeadHint),
    find.byKey(FaceCameraScreen.problemKey),
    find.byKey(FaceCameraScreen.countKey),
  ]) {
    if (f.evaluate().isEmpty) continue;
    expect(
      t.getRect(f).bottom,
      lessThanOrEqualTo(t.getRect(timer).top),
      reason: state,
    );
  }
}

void main() {
  useBuddyRenderScale();
  setUpAll(() async {
    await initSocialTestStorage();
    shotsDir = r'build\face_screens';
  });

  Future<void> save(WidgetTester t, String name) async {
    for (var i = 0; i < 2; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
    await shot(t, name);
  }

  testWidgets('hint screens at 392x800 and with large text', (t) async {
    for (final scale in [1.0, 1.6]) {
      for (final h in FaceHint.values) {
        await pumpPhone(
          t,
          FaceResultScreen(
            kind: FaceResultKind.failed,
            triesLeft: 2,
            hint: h,
            onPrimary: () {},
            onSecondary: () {},
          ),
          size: const Size(392, 800),
          devicePixelRatio: 2,
          textScale: scale,
        );
        await t.pump();
        expect(t.takeException(), isNull, reason: '${h.name} x$scale');
        await t.pumpWidget(const SizedBox.shrink());
      }
    }
  });

  for (final size in _sizes.entries) {
    testWidgets('camera states at ${size.key}', (t) async {
      for (final state in _states.entries) {
        final source = _FaceSource(state.key == '02_dark');
        final session = FaceCaptureSession(
          steps: [FaceStep.blink, FaceStep.turnLeft],
          source: source,
        );
        await t.pumpWidget(const SizedBox.shrink());
        await pumpPhone(
          t,
          FaceCameraScreen(
            capture: session,
            onOutcome: (_) {},
            onClose: () {},
            haptic: () async {},
          ),
          size: size.value,
          devicePixelRatio: 2,
        );
        session.cue.value = state.value;
        await t.pump();
        await save(t, '${size.key}_${state.key}');
        expect(t.takeException(), isNull, reason: state.key);
        _clearOfTimer(t, state.key);
        await t.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('hint screens at ${size.key}', (t) async {
      for (final h in FaceHint.values) {
        await pumpPhone(
          t,
          FaceResultScreen(
            kind: FaceResultKind.failed,
            triesLeft: 2,
            hint: h,
            onPrimary: () {},
            onSecondary: () {},
          ),
          size: size.value,
          devicePixelRatio: 2,
        );
        await save(t, '${size.key}_hint_${h.name}');
        expect(t.takeException(), isNull, reason: '${h.name}');
        await t.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('time ran out at ${size.key}', (t) async {
      await pumpPhone(
        t,
        FaceResultScreen(
          kind: FaceResultKind.timedOut,
          onPrimary: () {},
          onSecondary: () {},
        ),
        size: size.value,
        devicePixelRatio: 2,
      );
      await save(t, '${size.key}_11_timed_out');
      expect(t.takeException(), isNull);
    });
  }

  for (final prompt in [FacePrompt.blink, FacePrompt.turnRight]) {
    testWidgets('large text on the small phone: ${prompt.name}', (t) async {
      final session = FaceCaptureSession(
        steps: [FaceStep.blink, FaceStep.turnLeft],
        source: _FaceSource(false),
      );
      await pumpPhone(
        t,
        FaceCameraScreen(
          capture: session,
          onOutcome: (_) {},
          onClose: () {},
          haptic: () async {},
        ),
        size: _sizes['320x640']!,
        devicePixelRatio: 2,
        // The screen caps it at 1.3.
        textScale: 1.6,
      );
      session.cue.value = _cue(prompt, problem: FaceProblem.bright, blinks: 1);
      await t.pump();
      await save(t, '320x640_text_large_${prompt.name}');
      expect(t.takeException(), isNull);
      final chip = t.getRect(
        find
            .ancestor(
              of: find.byKey(FaceCameraScreen.promptKey),
              matching: find.byType(Container),
            )
            .first,
      );
      final outline =
          t.widget<CustomPaint>(find.byKey(FaceCameraScreen.ringKey)).painter!
              as FaceOutlinePainter;
      expect(chip.bottom, lessThanOrEqualTo(outline.rect.top));
      _clearOfTimer(t, 'large text ${prompt.name}');
      await t.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('small phone with a button bar and large text', (t) async {
    final session = FaceCaptureSession(
      steps: [FaceStep.blink, FaceStep.turnLeft],
      source: _FaceSource(false),
    );
    await pumpPhone(
      t,
      FaceCameraScreen(
        capture: session,
        onOutcome: (_) {},
        onClose: () {},
        haptic: () async {},
      ),
      size: _sizes['320x640']!,
      devicePixelRatio: 2,
      textScale: 1.6,
    );
    t.view.padding = const FakeViewPadding(top: 56, bottom: 96);
    t.view.viewPadding = t.view.padding;
    session.cue.value = _cue(
      FacePrompt.blink,
      problem: FaceProblem.bright,
      blinks: 1,
    );
    await t.pump();
    await save(t, '320x640_text_large_button_bar');
    expect(t.takeException(), isNull);
    _clearOfTimer(t, 'button bar');
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('head loop poses', (t) async {
    await pumpPhone(
      t,
      ColoredBox(
        color: FaceCameraScreen.backdrop,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final p in FacePrompt.values)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final phase in [0.0, 0.35, 0.5, 0.9])
                    CustomPaint(
                      size: const Size(75, 90),
                      painter: FaceHeadPainter(prompt: p, rest: phase),
                    ),
                ],
              ),
          ],
        ),
      ),
      size: _sizes['360x780']!,
      devicePixelRatio: 2,
    );
    await save(t, 'head_poses');
  });
}
