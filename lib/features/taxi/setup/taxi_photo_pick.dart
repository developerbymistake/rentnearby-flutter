import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../design/design.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/photo_upload/app_photo_pick.dart';
import '../../../utils/photo_upload/photo_pick_strings.dart';
import '../../taxi_driver/strings/taxi_photo_strings.dart';

abstract final class TaxiPhotoPick {
  static Future<File?> pick(BuildContext context, {required Future<void> Function(String type) onDenied}) async {
    final tone = ListingTone.coral;
    final source = await Sheet3D.show<ImageSource>(
      context,
      builder: (sheetCtx) => Sheet3D(
        tone: tone,
        art: ListingArt.camera,
        title: 'Add Photo',
        centerTitle: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SheetOptionCard(
            tone: tone,
            art: ListingArt.camera,
            title: 'Take Photo',
            subtitle: 'Use camera to capture now',
            onTap: () => Navigator.pop(sheetCtx, ImageSource.camera),
          ),
          SheetOptionCard(
            tone: ListingTone.indigo,
            art: ListingArt.sunrise,
            title: 'Choose from Gallery',
            subtitle: 'Pick an existing photo',
            onTap: () => Navigator.pop(sheetCtx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null) return null;
    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (status.isPermanentlyDenied && context.mounted) await onDenied('Camera');
        return null;
      }
    }
    final picked = await AppPhotoPick.pickOne(source, onFailed: () => AppToast.error(TaxiPhotoStrings.photoPickFailed));
    if (picked == null) return null;
    return File(picked.path);
  }

  // Taxi photos step: camera gives one photo, the gallery several (at most [remaining]).
  static Future<List<File>> pickMany(BuildContext context, {required int remaining, required ListingTone tone, required Future<void> Function(String type) onDenied}) async {
    final source = await Sheet3D.show<ImageSource>(
      context,
      builder: (sheetCtx) => Sheet3D(
        tone: tone,
        art: ListingArt.camera,
        title: PhotoPickStrings.sheetTitle,
        subtitle: PhotoPickStrings.sheetSubtitle,
        centerTitle: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SheetOptionCard(
            tone: tone,
            art: ListingArt.camera,
            title: PhotoPickStrings.cameraTitle,
            subtitle: PhotoPickStrings.cameraSubtitle,
            onTap: () => Navigator.pop(sheetCtx, ImageSource.camera),
          ),
          SheetOptionCard(
            tone: tone,
            art: ListingArt.sunrise,
            title: PhotoPickStrings.galleryTitle,
            subtitle: PhotoPickStrings.gallerySubtitle,
            onTap: () => Navigator.pop(sheetCtx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null) return const [];
    if (source == ImageSource.camera) {
      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (status.isPermanentlyDenied && context.mounted) await onDenied(PhotoPickStrings.camera);
        return const [];
      }
      final shot = await AppPhotoPick.pickOne(source, onFailed: () => AppToast.error(TaxiPhotoStrings.photoPickFailed));
      return shot == null ? const [] : [File(shot.path)];
    }
    final picked = await AppPhotoPick.pickGallery(remaining, onFailed: () => AppToast.error(TaxiPhotoStrings.photoPickFailed));
    return [for (final f in picked) File(f.path)];
  }

  static Future<String?> reject(File f) async => switch (await AppPhotoPick.accept(f)) {
        PhotoReject.wrongType => TaxiPhotoStrings.photoWrongType,
        PhotoReject.tooLarge => TaxiPhotoStrings.photoTooLarge,
        null => null,
      };
}
