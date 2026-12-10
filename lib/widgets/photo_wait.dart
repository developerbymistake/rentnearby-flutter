import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../design/design.dart';

/// "Please wait..." while photos upload: it takes every tap, so nothing can be pressed twice.
class PhotoWaitOverlay extends StatelessWidget {
  const PhotoWaitOverlay({super.key, this.caption = uploading});

  static const String title = 'Please wait...';
  static const String uploading = 'Uploading your photo';
  static const String uploadingMany = 'Uploading your photos';

  final String? caption;

  @override
  Widget build(BuildContext context) =>
      BusyOverlay3D(tone: ListingTone.indigo, art: ListingArt.camera, message: title, caption: caption);

  /// For an upload with no screen of its own: covers the app (tabs included) and blocks Back until [task] ends.
  static Future<T> during<T>(Future<T> Function() task) async {
    final nav = Get.key.currentState;
    if (nav == null) return task();
    final route = RawDialogRoute<void>(
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      pageBuilder: (_, _, _) => const PopScope(canPop: false, child: PhotoWaitOverlay()),
    );
    nav.push(route);
    try {
      return await task();
    } finally {
      if (route.isActive) route.navigator?.removeRoute(route);
    }
  }
}
