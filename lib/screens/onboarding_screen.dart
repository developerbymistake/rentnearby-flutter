import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/auth_controller.dart';
import '../controllers/user_photos_controller.dart';
import '../design/design.dart';
import '../features/owner_core/onboarding/onboarding_exit.dart';
import '../features/social/a/onboarding/onboarding_controller.dart';
import '../features/social/a/onboarding/onboarding_photos.dart';
import '../features/social/a/onboarding/onboarding_steps.dart';
import '../features/social/a/photos/photos_strings.dart';
import '../utils/app_toast.dart';
import '../widgets/global_location_gates.dart';
import '../widgets/photo_wait.dart';

/// Last traveller sign-up page: Home city above the rules, then the 2 to 3 photos; bar segment 3 of 3.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.photos});

  /// Null = the screen makes its own.
  final UserPhotosController? photos;
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _auth = Get.find<AuthController>();
  final _scroll = ScrollController();
  late final String _tag = 'onboarding-${identityHashCode(this)}';
  late final OnboardingController _c;
  bool _created = false;

  @override
  void initState() {
    super.initState();
    // Before the controller below: it reads the location once, in onInit.
    GlobalLocationGates.ensureLocation();
    _c = Get.put(OnboardingController(
        photos: Get.put(widget.photos ?? UserPhotosController(), tag: _tag),
      ), tag: _tag);
    WidgetsBinding.instance.addPostFrameCallback((_) => _leaveIfDone());
  }

  // The server may have saved the profile while the answer was lost: the stored user is then behind.
  Future<void> _leaveIfDone() async {
    if (_auth.user.value?.profileCompleted ?? true) return;
    await _auth.refreshProfile();
    if (!mounted || _created || _c.submitting.value) return;
    if (_auth.user.value?.profileCompleted ?? false) Get.offAllNamed(_auth.postLoginRoute);
  }

  @override
  void dispose() {
    Get.delete<OnboardingController>(tag: _tag);
    Get.delete<UserPhotosController>(tag: _tag);
    _scroll.dispose();
    super.dispose();
  }

  // Opened from Profile (pushed over another page): Back leaves. As the login gate nothing is below.
  bool get _canLeave => !_created && Navigator.of(context).canPop();

  void _back() {
    if (_c.submitting.value) return;
    if (_canLeave) Navigator.of(context).pop();
  }

  Future<void> _primary() async {
    if (_c.submitting.value || _auth.isLoading.value) return;
    if (!_created) {
      final ok = await _c.finish();
      if (!mounted) return;
      if (!ok) {
        final e = _c.error.value ??
            (_c.photos.showFailureToast ? _c.photos.failureLine : null);
        if (e != null) AppToast.error(e);
        return;
      }
      setState(() => _created = true);
    }
    Get.offAllNamed(_auth.postLoginRoute);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Stack(
        children: [
          OnbShell(
            scroll: _scroll,
            segments: ObLook.travellerSegments,
            segment: ObLook.segPhotos,
            title: PhotosStrings.onboardTitle,
            sub: PhotosStrings.onboardSub,
            onBack: _canLeave ? _back : null,
            onMenu: !_canLeave ? (r) => OnboardingExit.openMenu(context, isDraft: true, hasDraft: false, anchor: r) : null,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ObHomeCity(c: _c),
                Gap.v(10),
                PhotosBody(controller: _c.photos),
              ],
            ),
            footer: Obx(() => OnbBottom(
                  label: _c.photos.failed.value ? PhotosStrings.tryAgain : PhotosStrings.uploadButton,
                  enabled: _created || _c.ready,
                  loading: _c.submitting.value || _auth.isLoading.value,
                  hint: _created ? null : _c.missingHint,
                  onTap: _primary,
                )),
          ),
          Obx(() => _c.submitting.value
              ? Positioned.fill(
                  child: PhotoWaitOverlay(caption: _c.photos.busy.value ? PhotoWaitOverlay.uploadingMany : null),
                )
              : const SizedBox.shrink()),
        ],
      ),
    );
  }
}
