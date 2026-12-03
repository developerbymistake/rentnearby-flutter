import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../config/profile_photo_strings.dart';
import '../controllers/auth_controller.dart';
import '../controllers/profile_photo_controller.dart';
import '../design/design.dart';
import '../design/extra/ext_auth.dart';
import '../features/owner_core/onboarding/onboarding_exit.dart';
import '../features/social/a/onboarding/onboarding_controller.dart';
import '../features/social/a/onboarding/onboarding_steps.dart';
import '../features/social/a/social_strings_a.dart';
import '../utils/app_toast.dart';

/// Traveller wizard (mock O8 You, O10 Your profile); bar segments 3 and 4 of the Traveller path.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _auth = Get.find<AuthController>();
  final _photo = ProfilePhotoController.ensure();
  final _aboutCtrl = TextEditingController();
  final _aboutFocus = FocusNode();
  final _scroll = ScrollController();
  late final String _tag = 'onboarding-${identityHashCode(this)}';
  late final OnboardingController _c;
  bool _created = false;
  bool _uploadFailed = false;
  Worker? _aboutWorker;

  @override
  void initState() {
    super.initState();
    _c = Get.put(OnboardingController(), tag: _tag);
    _aboutCtrl.text = _c.about.value;
    _aboutWorker = ever<String>(_c.about, (v) {
      if (_aboutCtrl.text != v) _aboutCtrl.text = v;
    });
  }

  @override
  void dispose() {
    _aboutWorker?.dispose();
    Get.delete<OnboardingController>(tag: _tag);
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
    FocusScope.of(context).unfocus();
    if (_c.back()) {
      _top();
    } else if (_canLeave && !_c.submitting.value) {
      Navigator.of(context).pop();
    }
  }

  void _skipPhoto() {
    if (_photo.active) return;
    _photo.discard();
    Get.offAllNamed(_auth.postLoginRoute);
  }

  Widget? _bottomLink() {
    if (_created && _uploadFailed) {
      return AuthTextLink(tone: ListingTone.indigo, label: SocialStringsA.skipForNow, onTap: _photo.busy.value ? null : _skipPhoto);
    }
    return null;
  }

  Future<void> _primary() async {
    FocusScope.of(context).unfocus();
    if (!_c.isLast) {
      if (_c.next()) _top();
      return;
    }
    if (_c.submitting.value || _auth.isLoading.value || _photo.active) return;
    if (_created) {
      await _uploadThenGo();
      return;
    }
    if (_photo.localPath.value != null && !await _photo.online()) return;
    final ok = await _c.finish();
    if (!mounted) return;
    if (!ok) {
      final e = _c.error.value;
      if (e != null) AppToast.error(e);
      return;
    }
    setState(() => _created = true);
    await _uploadThenGo();
  }

  // A photo picked on basic details whose upload failed there is retried here; usually there is none.
  Future<void> _uploadThenGo() async {
    if (_photo.localPath.value == null) {
      Get.offAllNamed(_auth.postLoginRoute);
      return;
    }
    if (!await _photo.online()) return;
    final ok = await _photo.upload();
    if (!mounted) return;
    if (ok) {
      Get.offAllNamed(_auth.postLoginRoute);
    } else if (!_uploadFailed) {
      setState(() => _uploadFailed = true);
    }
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
        final last = step == OnboardingController.stepCount - 1;
        return OnbShell(
          scroll: _scroll,
          segments: ObLook.travellerSegments,
          segment: last ? ObLook.segProfile : ObLook.segYou,
          title: last ? SocialStringsA.obProfileTitle : SocialStringsA.aboutYou,
          sub: last ? SocialStringsA.obProfileSub : SocialStringsA.obYouSub,
          onBack: step > 0 || _canLeave ? _back : null,
          onMenu: !_canLeave ? (r) => OnboardingExit.openMenu(context, isDraft: true, hasDraft: false, anchor: r) : null,
          body: last ? OnboardingStepAbout(c: _c, aboutCtrl: _aboutCtrl, aboutFocus: _aboutFocus) : OnboardingStepYou(c: _c),
          footer: Obx(() => OnbBottom(
                label: last ? (_uploadFailed ? ProfilePhotoStrings.tryAgain : SocialStringsA.finish) : SocialStringsA.next,
                enabled: _created || _c.canNext,
                loading: _c.submitting.value || _auth.isLoading.value || _photo.busy.value,
                hint: _created ? null : _c.missingHint,
                onTap: _primary,
                link: _bottomLink(),
              )),
        );
      }),
    );
  }
}
