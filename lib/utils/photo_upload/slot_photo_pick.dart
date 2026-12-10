import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app_toast.dart';
import 'add_photo_sheet.dart';
import 'app_photo_pick.dart';
import 'photo_pick_strings.dart';
import 'profile_photo_pick.dart';

/// Picking for the photo slots: adds never crop (the server squares the picture); a replace crops like the profile photo.
abstract final class SlotPhotoPick {
  // Gallery fills up to [remaining] free slots at once; the camera adds one.
  static Future<List<String>> add(BuildContext context, int remaining) async {
    if (remaining <= 0) return const [];
    final source = await AddPhotoSheet.show(context);
    if (source == null) return const [];
    if (!context.mounted) return const [];
    final List<XFile> picked;
    if (source == ImageSource.camera) {
      if (!await ProfilePhotoPick.ensureCamera(context)) return const [];
      final one = await AppPhotoPick.pickOne(source, onFailed: _failed);
      picked = one == null ? const [] : [one];
    } else {
      picked = await AppPhotoPick.pickGallery(remaining, onFailed: _failed);
    }
    final out = <String>[];
    for (final x in picked) {
      final reject = await AppPhotoPick.accept(File(x.path));
      if (reject == null) {
        out.add(x.path);
      } else {
        AppToast.error(
          reject == PhotoReject.tooLarge
              ? PhotoPickStrings.tooLarge
              : PhotoPickStrings.wrongType,
        );
      }
    }
    return out;
  }

  static Future<({String path, bool noFace})?> replace(BuildContext context, {required Future<bool> Function(String path) lacksFace}) async {
    var noFace = false;
    final file = await ProfilePhotoPick.pick(context, lacksFace: (p) async => noFace = await lacksFace(p));
    return file == null ? null : (path: file.path, noFace: noFace);
  }

  static void _failed() => AppToast.error(PhotoPickStrings.pickFailed);
}
