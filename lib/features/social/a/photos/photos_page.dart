import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/user_photos_strings.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../../controllers/user_photos_controller.dart';
import '../../../../design/design.dart';
import '../../../../utils/app_toast.dart';
import '../../../../widgets/photo_wait.dart';
import '../../../face/face_gate.dart';
import '../onboarding/onboarding_photos.dart';
import 'photo_sheets.dart';
import 'photos_strings.dart';

/// "Your photos": 1 big + 2 small, changes are chosen locally and saved by ONE call. With [gate] (admin removed a photo, fewer than 2 remain)
/// the page cannot be left until 2 are saved.
class PhotosPage extends StatefulWidget {
  const PhotosPage({super.key, this.gate = false, this.controller});

  final bool gate;
  final UserPhotosController? controller;

  @override
  State<PhotosPage> createState() => _PhotosPageState();
}

class _PhotosPageState extends State<PhotosPage> {
  late final UserPhotosController _c =
      widget.controller ?? Get.put(UserPhotosController(), tag: _tag);
  late final String _tag = 'your-photos-${identityHashCode(this)}';

  @override
  void initState() {
    super.initState();
    if (!_c.loaded.value) _loadAndRelease();
  }

  Future<void> _loadAndRelease() async {
    await _c.load();
    await _releaseGate();
  }

  Future<bool> _releaseGate() async {
    if (!widget.gate || !mounted || !_c.ready || _c.changed) return false;
    final auth = Get.find<AuthController>();
    await auth.refreshProfile();
    final user = auth.user.value;
    if (!mounted || user == null || auth.needsPhotosPage) return false;
    Get.offAllNamed(auth.postLoginRoute);
    return true;
  }

  bool get _recheck =>
      widget.gate && _c.loaded.value && _c.ready && !_c.changed;

  bool _confirming = false;

  Future<void> _confirmDiscard() async {
    if (_confirming) return;
    _confirming = true;
    final discard = await PhotoSheets.confirmDiscard(context);
    _confirming = false;
    if (discard && mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    if (widget.controller == null) Get.delete<UserPhotosController>(tag: _tag);
    super.dispose();
  }

  Future<void> _tapFilled(BuildContext context, int i) async {
    final act = await _c.pickOnce(
      () => PhotoSheets.actions(context, index: i, canRemove: _c.canRemove),
    );
    if (act == null || !context.mounted) return;
    switch (act) {
      case PhotoAction.change:
        await PhotosBody.replaceFlow(context, _c, i);
      case PhotoAction.makeMain:
        _c.makeMain(i);
      case PhotoAction.remove:
        _c.removeAt(i);
    }
  }

  Future<void> _save() async {
    if (_c.busy.value || _confirming) return;
    if (_recheck) {
      if (!await _releaseGate() && mounted)
        AppToast.error(UserPhotosStrings.couldNotLoad);
      return;
    }
    if (!_c.failed.value && _c.needsWarning) {
      _confirming = true;
      final go = await PhotoSheets.confirmChange(context);
      _confirming = false;
      if (!go) return;
    }
    if (!mounted) return;
    final wasVerified = _c.needsWarning;
    final ok = await _c.save();
    if (!mounted) return;
    if (ok) {
      AppToast.success(PhotosStrings.saved);
      if (wasVerified) await FaceGate.offerReverify(context, wasVerified: true);
      if (widget.gate) {
        final auth = Get.find<AuthController>();
        if (!auth.needsPhotosPage) Get.offAllNamed(auth.postLoginRoute);
      }
    } else if (_c.showFailureToast) {
      AppToast.error(_c.failureLine!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = OnbShell(
      title: widget.gate ? PhotosStrings.onboardTitle : PhotosStrings.pageTitle,
      sub: widget.gate ? PhotosStrings.onboardSub : PhotosStrings.pageSub,
      onBack: widget.gate ? null : () => Navigator.of(context).maybePop(),
      onMenu: null,
      body: Obx(() {
        if (!_c.loaded.value) {
          return _c.loadFailed.value
              ? Padding(
                  padding: DS.gapInsets(t: 24),
                  child: StateCard.error(
                    title: UserPhotosStrings.couldNotLoad,
                    actionLabel: PhotosStrings.tryAgain,
                    onAction: _loadAndRelease,
                  ),
                )
              : Padding(
                  padding: DS.gapInsets(t: 24),
                  child: SkeletonBox(
                    height: DS.s(240),
                    borderRadius: DS.circular(26),
                  ),
                );
        }
        return PhotosBody(
          controller: _c,
          mode: PhotosMode.manager,
          onTapFilled: _tapFilled,
        );
      }),
      footer: Obx(
        () => OnbBottom(
          label: _c.failed.value
              ? PhotosStrings.tryAgain
              : PhotosStrings.saveButton,
          enabled: _c.failed.value ? !_c.busy.value : (_c.canSave || _recheck),
          loading: _c.busy.value,
          onTap: _save,
          link: widget.gate
              ? OnbTextAction(
                  label: PhotosStrings.logOut,
                  onTap: _c.busy.value
                      ? null
                      : Get.find<AuthController>().logout,
                )
              : null,
        ),
      ),
    );
    return Obx(() {
      final busy = _c.busy.value;
      final dirty = _c.loaded.value && _c.changed;
      final guard = widget.gate || busy;
      return PopScope(
        canPop: !guard && !dirty,
        onPopInvokedWithResult: (didPop, _) =>
            didPop || guard ? null : _confirmDiscard(),
        child: Stack(
          children: [
            page,
            if (busy) const Positioned.fill(child: PhotoWaitOverlay(caption: PhotoWaitOverlay.uploadingMany)),
          ],
        ),
      );
    });
  }
}
