import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Faces ML Kit finds in an image file (read by `InputImage.fromFilePath`, which takes the rotation from the file).
typedef FaceCounter = Future<int> Function(String path);

/// On-phone look for a face in a traveller's profile photo before it is uploaded. When the look itself fails the photo goes
/// through: the server check and face verification still apply.
abstract final class PhotoFaceCheck {
  static const String missing = 'Please choose a photo that shows your face';

  /// ML Kit asks for at least 480x360 and faces of at least 100x100, so a smaller picture is enlarged and looked at again.
  static const int minShortSide = 480;
  static const int _maxLongSide = 2048;
  static const Duration _limit = Duration(seconds: 10);

  @visibleForTesting
  static FaceCounter counter = mlKitCount;

  static Future<bool> lacksFace(String path) async {
    try {
      if (await counter(path).timeout(_limit) > 0) return false;
      final bigger = await enlarged(path);
      if (bigger == null) return true;
      try {
        return await counter(bigger.path).timeout(_limit) == 0;
      } finally {
        await bigger.parent.delete(recursive: true);
      }
    } catch (e) {
      debugPrint('photo.face.check_failed $e');
      return false;
    }
  }

  /// A temporary upright copy with the short side at [minShortSide]; null when the picture is already that big.
  @visibleForTesting
  static Future<File?> enlarged(String path) async {
    final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    try {
      final short = image.width < image.height ? image.width : image.height;
      final long = image.width < image.height ? image.height : image.width;
      var scale = minShortSide / short;
      if (long * scale > _maxLongSide) scale = _maxLongSide / long;
      if (scale <= 1) return null;
      final width = (image.width * scale).round(), height = (image.height * scale).round();
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawImageRect(
        image,
        ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final big = await picture.toImage(width, height);
      picture.dispose();
      final data = await big.toByteData(format: ui.ImageByteFormat.png);
      big.dispose();
      final dir = await Directory.systemTemp.createTemp('face_look');
      return File('${dir.path}/big.png').writeAsBytes(data!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  }

  @visibleForTesting
  static Future<int> mlKitCount(String path) async {
    final detector = FaceDetector(
      options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate, minFaceSize: 0.1),
    );
    try {
      return (await detector.processImage(InputImage.fromFilePath(path))).length;
    } finally {
      try {
        await detector.close();
      } catch (_) {}
    }
  }
}
