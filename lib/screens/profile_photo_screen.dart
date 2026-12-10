import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../config/profile_photo_strings.dart';
import '../controllers/auth_controller.dart';
import '../controllers/profile_photo_controller.dart';
import '../design/design.dart';
import '../utils/app_toast.dart';
import '../utils/photo_upload/photo_check.dart';
import '../widgets/photo_wait.dart';
import '../widgets/profile_photo_circle.dart';

class ProfilePhotoScreen extends StatefulWidget {
  const ProfilePhotoScreen({super.key});
  @override
  State<ProfilePhotoScreen> createState() => _ProfilePhotoScreenState();
}

class _ProfilePhotoScreenState extends State<ProfilePhotoScreen> with TickerProviderStateMixin {
  final _auth = Get.find<AuthController>();
  final _photo = ProfilePhotoController.ensure();
  static final ListingTone _tone = ListingTone.indigo;
  bool _photoBad = false;
  late final AnimationController _enter =
      AnimationController(duration: const Duration(milliseconds: 600), vsync: this);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _leaveIfStillSet());
  }

  // The stored user may be stale (admin removed the picture): decide on a fresh profile.
  Future<void> _leaveIfStillSet() async {
    try {
      await _auth.refreshProfile();
    } catch (_) {}
    if (!mounted || _photo.busy.value) return;
    if (_auth.user.value?.profilePhotoUrl != null) {
      Get.offAllNamed(_auth.postLoginRoute);
    } else {
      setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (KitMotion.reduce(context)) {
      _enter.value = 1;
    } else if (!_enter.isAnimating && _enter.value == 0) {
      _enter.forward();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (await _photo.choose(context) && mounted) setState(() => _photoBad = false);
  }

  Future<void> _continue() async {
    if (_photo.active || _auth.isLoggingOut.value) return;
    if (_photo.localPath.value == null) {
      setState(() => _photoBad = true);
      AppToast.error(ProfilePhotoStrings.addTitle);
      return;
    }
    if (_photo.refused.value) {
      AppToast.error(PhotoCheck.rejected);
      return;
    }
    if (!await _photo.online()) return;
    final ok = await _photo.upload();
    if (ok && mounted) Get.offAllNamed(_auth.postLoginRoute);
  }

  @override
  Widget build(BuildContext context) {
    final removed = _auth.user.value?.profilePhotoRemoved ?? false;
    final page = PopScope(
      canPop: false,
      child: KitStatusBar(
        lightIcons: false,
        child: Scaffold(
          backgroundColor: DesignColors.scaffold,
          body: DecoratedBox(
            decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SafeArea(
                      bottom: false,
                      child: TemplateEntrance(
                        animation: templateInterval(_enter, 0, 2),
                        animationController: _enter,
                        child: LayoutBuilder(
                          builder: (context, box) => SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(minHeight: box.maxHeight),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _heading(removed),
                                  Padding(
                                    padding: DS.sym(h: 18, v: 24),
                                    child: ProfilePhotoBlock(controller: _photo, bad: _photoBad, onTap: _pickPhoto, tapRetries: false, large: true),
                                  ),
                                  Gap.v(48),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  TemplateEntrance(
                    animation: templateInterval(_enter, 1, 2),
                    animationController: _enter,
                    child: PinnedBar(
                      dock: false,
                      children: [
                        Obx(() => ProfilePhotoSubmitButton(
                              tone: _tone,
                              label: ProfilePhotoStrings.continueLabel,
                              ready: _photo.localPath.value != null,
                              loading: _photo.busy.value,
                              onTap: _continue,
                            )),
                        Obx(() => WhitePillButton(
                              tone: _tone,
                              label: ProfilePhotoStrings.logOut,
                              onTap: _photo.busy.value || _auth.isLoggingOut.value ? null : _auth.logout,
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Stack(
      children: [
        page,
        Obx(() => _photo.busy.value ? const Positioned.fill(child: PhotoWaitOverlay()) : const SizedBox.shrink()),
      ],
    );
  }

  Widget _heading(bool removed) => Padding(
        padding: DS.insets(l: 18, t: 48, r: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(ProfilePhotoStrings.addTitle, textAlign: TextAlign.center, style: Ink3D.text(24, FontWeight.w700, Ink3D.title, height: 1.25)),
            ),
            Gap.v(6),
            Text(
              removed ? ProfilePhotoStrings.removedSubtitle : 'Just one more step',
              textAlign: TextAlign.center,
              style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.4),
            ),
          ],
        ),
      );
}
