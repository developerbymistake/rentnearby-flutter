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
import '../features/social/a/social_strings_a.dart';
import '../utils/app_toast.dart';
import '../widgets/global_location_gates.dart';
import '../widgets/photo_wait.dart';

/// Traveller wizard: Your basics, Your profile and Add your photos; bar segments 3, 4 and 5 of 5.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.photos});

  /// Null = the screen makes its own.
  final UserPhotosController? photos;
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _auth = Get.find<AuthController>();
  final _aboutCtrl = TextEditingController();
  final _aboutFocus = FocusNode();
  final _scroll = ScrollController();
  late final String _tag = 'onboarding-${identityHashCode(this)}';
  late final OnboardingController _c;
  bool _created = false;
  Worker? _aboutWorker;

  @override
  void initState() {
    super.initState();
    // Before the controller below: it reads the location once, in onInit.
    GlobalLocationGates.ensureLocation();
    _c = Get.put(OnboardingController(
        photos: Get.put(widget.photos ?? UserPhotosController(), tag: _tag),
      ), tag: _tag);
    _aboutCtrl.text = _c.about.value;
    _aboutWorker = ever<String>(_c.about, (v) {
      if (_aboutCtrl.text != v) _aboutCtrl.text = v;
    });
  }

  @override
  void dispose() {
    _aboutWorker?.dispose();
    Get.delete<OnboardingController>(tag: _tag);
    Get.delete<UserPhotosController>(tag: _tag);
    _aboutCtrl.dispose();
    _aboutFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  // Opened from Profile (pushed over another page): step 1 Back leaves. As the login gate nothing is below.
  bool get _canLeave => !_created && Navigator.of(context).canPop();

  void _back() {
    if (_c.submitting.value) return;
    FocusScope.of(context).unfocus();
    if (_c.back()) {
      _top();
    } else if (_canLeave && !_c.submitting.value) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _primary() async {
    FocusScope.of(context).unfocus();
    if (!_c.isLast) {
      if (_c.next()) _top();
      return;
    }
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
      child: Obx(() {
        final step = _c.step.value;
        final photos = step == OnboardingController.photosStep;
        final about = step == 1;
        final page = OnbShell(
          scroll: _scroll,
          segments: ObLook.travellerSegments,
          segment: photos
              ? ObLook.segPhotos
              : (about ? ObLook.segProfile : ObLook.segYou),
          title: photos
              ? PhotosStrings.onboardTitle
              : (about
                    ? SocialStringsA.obProfileTitle : SocialStringsA.obBasicsTitle),
          sub: photos
              ? PhotosStrings.onboardSub
              : (about ? SocialStringsA.obProfileSub : SocialStringsA.obYouSub),
          onBack: step > 0 || _canLeave ? _back : null,
          onMenu: !_canLeave ? (r) => OnboardingExit.openMenu(context, isDraft: true, hasDraft: false, anchor: r) : null,
          body: photos
              ? PhotosBody(controller: _c.photos)
              : about
              ? OnboardingStepAbout(c: _c, aboutCtrl: _aboutCtrl, aboutFocus: _aboutFocus) : OnboardingStepYou(c: _c),
          footer: Obx(() => OnbBottom(
                label: !photos
                  ? SocialStringsA.next
                  : (_c.photos.failed.value
                        ? PhotosStrings.tryAgain : PhotosStrings.uploadButton),
              enabled: _created || _c.canNext,
                loading: _c.submitting.value || _auth.isLoading.value,
              hint: _created ? null : _c.missingHint,
                onTap: _primary,
            )),
        );
        return Stack(
          children: [
            page,
            Obx(() => _c.submitting.value
                ? Positioned.fill(
                    child: PhotoWaitOverlay(caption: _c.photos.busy.value ? PhotoWaitOverlay.uploadingMany : null),
                  )
                : const SizedBox.shrink()),
          ],
        );
      }),
    );
  }
}
