import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../widgets/photo_permission_dialog.dart';
import '../app_toast.dart';
import 'add_photo_sheet.dart';
import 'app_photo_pick.dart';
import 'photo_pick_strings.dart';
import 'profile_photo_crop.dart';

abstract final class ProfilePhotoPick {
  // Null = cancelled or rejected (the toast is already shown).
  // With [lacksFace], an original it answers true for comes back uncropped: it is only shown with the reason, never sent.
  static Future<File?> pick(BuildContext context,
      {PhotoCropShape shape = PhotoCropShape.profile, Future<bool> Function(String path)? lacksFace}) async {
    final source = await AddPhotoSheet.show(context);
    if (source == null) return null;
    if (!context.mounted) return null;
    if (source == ImageSource.camera && !await ensureCamera(context))
      return null;
    final picked = await AppPhotoPick.pickOne(source, onFailed: () => AppToast.error(PhotoPickStrings.pickFailed));
    if (picked == null) return null;
    if (lacksFace != null && await lacksFace(picked.path)) return File(picked.path);
    File? cropped;
    try {
      cropped = await ProfilePhotoCrop.crop(picked.path, shape: shape);
    } finally {
      if (cropped?.path != picked.path) await _drop(File(picked.path));
    }
    if (cropped == null) return null;
    final reject = await AppPhotoPick.accept(cropped);
    if (reject != null) {
      await _drop(cropped);
      AppToast.error(reject == PhotoReject.tooLarge ? PhotoPickStrings.tooLarge : PhotoPickStrings.wrongType);
      return null;
    }
    return cropped;
  }

  static Future<bool> ensureCamera(BuildContext context) async {
    final status = await Permission.camera.request();
    if (status.isGranted) return true;
    if (status.isPermanentlyDenied && context.mounted)
      await _showPermissionDeniedDialog(context, PhotoPickStrings.camera);
    return false;
  }

  static Future<void> _drop(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Future<void> _showPermissionDeniedDialog(BuildContext context, String type) async {
    final ok = await showPhotoPermissionDialog(
      context,
      title: PhotoPickStrings.permissionTitle(type),
      body: PhotoPickStrings.permissionBody(type),
      cancelLabel: PhotoPickStrings.permissionCancel,
      confirmLabel: PhotoPickStrings.permissionOpenSettings,
    );
    if (ok == true) openAppSettings();
  }
}
