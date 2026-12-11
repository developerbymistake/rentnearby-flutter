import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../screens/profile_screen.dart';
import 'face_access_screen.dart';
import 'face_camera_screen.dart';
import 'face_checking_screen.dart';
import 'face_controller.dart';
import 'face_explainer_screen.dart';
import 'face_result_screen.dart';

/// The route `/face-verify`: one page that shows the screen of the current phase. Opens cold (from a push) as well.
class FaceFlowScreen extends StatefulWidget {
  const FaceFlowScreen({super.key, this.controller});

  final FaceController? controller;

  static const Key loadingKey = ValueKey('face_loading');

  @override
  State<FaceFlowScreen> createState() => _FaceFlowScreenState();
}

class _FaceFlowScreenState extends State<FaceFlowScreen>
    with WidgetsBindingObserver {
  /// Pages of this route that own the registered controller; a second one would share it and delete it under the first.
  static int _live = 0;

  late final FaceController _c = widget.controller ?? Get.put(FaceController());
  late final bool _owns = widget.controller == null;
  bool _duplicate = false;

  @override
  void initState() {
    super.initState();
    if (_owns && _live > 0) {
      _duplicate = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
      return;
    }
    if (_owns) _live++;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_c.open());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _c.onResumed();
    if (state == AppLifecycleState.paused) _c.onPaused();
  }

  @override
  void dispose() {
    if (!_duplicate) {
      WidgetsBinding.instance.removeObserver(this);
      if (_owns) {
        _live--;
        Get.delete<FaceController>();
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _duplicate
      ? const SizedBox.shrink()
      : Obx(() {
          final phase = _c.phase.value;
          return KeyedSubtree(key: ValueKey(phase), child: _screen(phase));
        });

  Widget _screen(FacePhase p) {
    switch (p) {
      case FacePhase.loading:
        return const Scaffold(
          body: Center(
            key: FaceFlowScreen.loadingKey,
            child: CircularProgressIndicator(),
          ),
        );
      case FacePhase.explainer:
      case FacePhase.starting:
        return FaceExplainerScreen(
          onStart: _c.start,
          onBack: _c.exit,
          onPrivacy: ProfileActions.openPrivacy,
          busy: p == FacePhase.starting,
        );
      case FacePhase.locationNeeded:
        return Obx(
          () => FaceAccessScreen(
            kind: FaceAccessKind.location,
            onPrimary: _c.allowLocation,
            onSecondary: _c.exit,
            onBack: _c.exit,
            blocked: _c.accessBlocked.value,
          ),
        );
      case FacePhase.gpsOff:
        return FaceAccessScreen(
          kind: FaceAccessKind.gps,
          onPrimary: _c.enableGps,
          onSecondary: _c.start,
          onBack: _c.exit,
        );
      case FacePhase.cameraNeeded:
        return Obx(
          () => FaceAccessScreen(
            kind: FaceAccessKind.camera,
            onPrimary: _c.allowCamera,
            onSecondary: _c.exit,
            onBack: _c.exit,
            blocked: _c.accessBlocked.value,
          ),
        );
      case FacePhase.locationNotFound:
        return FaceAccessScreen(
          kind: FaceAccessKind.noFix,
          onPrimary: _c.tryAgain,
          onSecondary: _c.exit,
          onBack: _c.exit,
        );
      case FacePhase.camera:
        return FaceCameraScreen(
          capture: _c.newCapture(),
          onOutcome: _c.onCaptured,
          onClose: _c.exit,
        );
      case FacePhase.sending:
      case FacePhase.checking:
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => didPop ? null : _c.exit(),
          child: FaceCheckingScreen(onBack: _c.exit),
        );
      case FacePhase.offline:
        return FaceOfflineScreen(onRetry: _c.tryAgain, onCancel: _c.exit);
      case FacePhase.review:
        return FaceResultScreen(
          kind: FaceResultKind.review,
          onPrimary: _c.exit,
        );
      case FacePhase.verified:
        return FaceResultScreen(
          kind: FaceResultKind.verified,
          onPrimary: _c.exit,
        );
      case FacePhase.failed:
        return Obx(
          () => FaceResultScreen(
            kind: FaceResultKind.failed,
            triesLeft: _c.triesLeft.value,
            hint: _c.hint.value,
            onPrimary: _c.tryAgain,
            onSecondary: _c.exit,
          ),
        );
      case FacePhase.timedOut:
        return FaceResultScreen(
          kind: FaceResultKind.timedOut,
          onPrimary: _c.tryAgain,
          onSecondary: _c.exit,
        );
      case FacePhase.triesUsed:
        return Obx(
          () => FaceResultScreen(
            kind: FaceResultKind.triesUsed,
            nextTryAt: _c.nextTryAt.value,
            onPrimary: _c.exit,
          ),
        );
      case FacePhase.busy:
        return _retryScreen(FaceResultKind.busy);
      case FacePhase.limited:
        return _retryScreen(FaceResultKind.limited);
      case FacePhase.unavailable:
        return _retryScreen(FaceResultKind.unavailable);
      case FacePhase.cameraProblem:
        return _retryScreen(FaceResultKind.cameraProblem);
    }
  }

  Widget _retryScreen(FaceResultKind kind) => FaceResultScreen(
    kind: kind,
    onPrimary: _c.tryAgain,
    onSecondary: _c.exit,
  );
}
