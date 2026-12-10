import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

import 'face_capture.dart';
import 'face_challenge.dart';

/// Live frames go to the ML Kit face detector (turn, blink, position); each taken picture goes once to the face mesh.
class CameraFaceSource implements FaceFrameSource, FaceRegionMeter {
  static const ResolutionPreset preset = ResolutionPreset
      .medium; // to measure: picture size against the 1 MiB total

  static const int _nose = 1;
  static const int _edgeA = 234;
  static const int _edgeB = 454;
  static const Duration _meshLimit = Duration(seconds: 3);

  static const Map<DeviceOrientation, int> _deviceDegrees = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  CameraController? _controller;
  CameraDescription? _camera;
  FaceDetector? _detector;
  FaceMeshDetector? _mesh;
  Future<void>? _reading;
  final StreamController<FaceSample> _out =
      StreamController<FaceSample>.broadcast();
  final Stopwatch _clock = Stopwatch();
  bool _processing = false;
  bool _stopped = false;
  bool _sizesLogged = false;

  /// Used until the session knows the frame shape: the middle of the picture.
  Rect _meterRegion = const Rect.fromLTRB(0.2, 0.2, 0.8, 0.7);

  @override
  set meterRegion(Rect region) => _meterRegion = region;

  @override
  Stream<FaceSample> get samples => _out.stream;

  @override
  Future<bool> start() async {
    try {
      final cameras = await availableCameras();
      final front = cameras.where(
        (c) => c.lensDirection == CameraLensDirection.front,
      );
      if (front.isEmpty) return false;
      _camera = front.first;
      final controller = CameraController(
        _camera!,
        preset,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      _controller = controller;
      await controller.initialize();
      _detector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableTracking: true,
          minFaceSize: 0.2,
          // For a steadier head angle; on a slow phone check that blinks are still seen.
          performanceMode: FaceDetectorMode.accurate,
        ),
      );
      _mesh = FaceMeshDetector(option: FaceMeshDetectorOptions.faceMesh);
      if (_stopped) return false;
      _clock.start();
      await controller.startImageStream(_onImage);
      return true;
    } catch (_) {
      await stop();
      return false;
    }
  }

  InputImageRotation? get _rotation {
    final c = _controller;
    final cam = _camera;
    if (c == null || cam == null || !c.value.isInitialized) return null;
    final device = _deviceDegrees[c.value.deviceOrientation];
    if (device == null) return null;
    return InputImageRotationValue.fromRawValue(
      (cam.sensorOrientation + device) % 360,
    );
  }

  void _onImage(CameraImage image) {
    final detector = _detector;
    final rotation = _rotation;
    if (_processing || _stopped || detector == null || rotation == null) return;
    _processing = true;
    _reading = _read(detector, image, rotation);
  }

  Future<void> _read(
    FaceDetector detector,
    CameraImage image,
    InputImageRotation rotation,
  ) async {
    try {
      // The camera plugin delivers NV21 as one tightly packed plane.
      if (image.planes.length != 1) return;
      final bytes = image.planes.first.bytes;
      final watch = Stopwatch()..start();
      final faces = await detector.processImage(
        InputImage.fromBytes(
          bytes: bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: InputImageFormat.nv21,
            bytesPerRow: image.planes.first.bytesPerRow,
          ),
        ),
      );
      final detectorMs = watch.elapsedMilliseconds;
      if (_stopped || _out.isClosed) return;
      final sideways =
          rotation == InputImageRotation.rotation90deg ||
          rotation == InputImageRotation.rotation270deg;
      final width = (sideways ? image.height : image.width).toDouble();
      final height = (sideways ? image.width : image.height).toDouble();
      if (!_sizesLogged) {
        _sizesLogged = true;
        debugPrint(
          'face.camera frame=${image.width}x${image.height}'
          ' rotation=${rotation.rawValue} preview=${_controller?.value.previewSize}',
        );
      }
      final area = faces.length == 1
          ? Rect.fromLTRB(
              faces.single.boundingBox.left / width,
              faces.single.boundingBox.top / height,
              faces.single.boundingBox.right / width,
              faces.single.boundingBox.bottom / height,
            )
          : _meterRegion;
      _out.add(
        sampleOf(
          faces,
          tMs: _clock.elapsedMilliseconds,
          width: width,
          height: height,
          brightness: lumaOf(
            bytes,
            width: image.width,
            height: image.height,
            bytesPerRow: image.planes.first.bytesPerRow,
            region: rawRegion(area, rotation.rawValue),
          ),
          detectorMs: detectorMs,
        ),
      );
    } catch (_) {
    } finally {
      _processing = false;
    }
  }

  /// The one face of an upright [width] x [height] frame; a second face is no sample, as the server refuses it.
  @visibleForTesting
  static FaceSample sampleOf(
    List<Face> faces, {
    required int tMs,
    required double width,
    required double height,
    required double brightness,
    int? detectorMs,
  }) {
    FaceSample none() => FaceSample.none(
      tMs,
      brightness: brightness,
      aspect: width / height,
      faces: faces.length,
      detectorMs: detectorMs,
    );
    if (faces.length != 1) return none();
    final face = faces.single;
    final yaw = face.headEulerAngleY;
    if (yaw == null) return none();
    final left = face.leftEyeOpenProbability;
    final right = face.rightEyeOpenProbability;
    return FaceSample(
      tMs: tMs,
      yaw: yaw,
      eyeOpen: left == null || right == null ? -1 : (left + right) / 2,
      faceRatio: face.boundingBox.width / width,
      centerX: face.boundingBox.center.dx / width,
      centerY: face.boundingBox.center.dy / height,
      faceHeightRatio: face.boundingBox.height / height,
      aspect: width / height,
      brightness: brightness,
      trackingId: face.trackingId,
      detectorMs: detectorMs,
    );
  }

  /// Coordinates relative to the face box: the server only uses ratios, so z shares the x scale.
  @visibleForTesting
  static FacePose? poseOf(List<FaceMesh> meshes) {
    if (meshes.isEmpty) return null;
    final mesh = meshes.reduce(
      (a, b) => a.boundingBox.width >= b.boundingBox.width ? a : b,
    );
    final box = mesh.boundingBox;
    if (box.width <= 0 || box.height <= 0) return null;
    final points = {for (final p in mesh.points) p.index: p};
    List<double>? at(int i) {
      final p = points[i];
      return p == null
          ? null
          : [
              (p.x - box.left) / box.width,
              (p.y - box.top) / box.height,
              p.z / box.width,
            ];
    }

    final nose = at(_nose);
    final a = at(_edgeA);
    final b = at(_edgeB);
    return nose == null || a == null || b == null
        ? null
        : FacePose(nose: nose, left: a, right: b);
  }

  /// An upright 0..1 rectangle as it lies in the sensor buffer, which is turned [rotation] degrees clockwise to stand upright.
  @visibleForTesting
  static Rect rawRegion(Rect upright, int rotation) => switch (rotation) {
    90 => Rect.fromLTRB(
      upright.top,
      1 - upright.right,
      upright.bottom,
      1 - upright.left,
    ),
    180 => Rect.fromLTRB(
      1 - upright.right,
      1 - upright.bottom,
      1 - upright.left,
      1 - upright.top,
    ),
    270 => Rect.fromLTRB(
      1 - upright.bottom,
      upright.left,
      1 - upright.top,
      upright.right,
    ),
    _ => upright,
  };

  /// Mean luma of [region] of the Y plane, from at most about 100 x 100 points.
  @visibleForTesting
  static double lumaOf(
    Uint8List bytes, {
    required int width,
    required int height,
    required int bytesPerRow,
    required Rect region,
  }) {
    final stride = bytesPerRow >= width ? bytesPerRow : width;
    final x0 = (region.left * width).floor().clamp(0, width);
    final x1 = (region.right * width).ceil().clamp(0, width);
    final y0 = (region.top * height).floor().clamp(0, height);
    final y1 = (region.bottom * height).ceil().clamp(0, height);
    final dx = (x1 - x0) > 50 ? (x1 - x0) ~/ 50 : 1;
    final dy = (y1 - y0) > 50 ? (y1 - y0) ~/ 50 : 1;
    var sum = 0;
    var n = 0;
    for (var y = y0; y < y1; y += dy) {
      for (var x = x0; x < x1; x += dx) {
        final i = y * stride + x;
        if (i >= bytes.length) break;
        sum += bytes[i];
        n++;
      }
    }
    return n == 0 ? 128 : sum / n;
  }

  @override
  Future<FacePicture?> takePicture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || c.value.isTakingPicture)
      return null;
    try {
      final file = await c.takePicture();
      try {
        final bytes = await file.readAsBytes();
        return FacePicture(bytes: bytes, pose: await _poseOfFile(file.path));
      } finally {
        try {
          await File(file.path).delete();
        } catch (_) {}
      }
    } catch (_) {
      return null;
    }
  }

  Future<FacePose?> _poseOfFile(String path) async {
    final mesh = _mesh;
    if (mesh == null) return null;
    try {
      return poseOf(
        await mesh
            .processImage(InputImage.fromFilePath(path))
            .timeout(_meshLimit),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Widget buildPreview() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return const SizedBox.shrink();
    final size = c.value.previewSize;
    if (size == null) return CameraPreview(c);
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.height,
          height: size.width,
          child: CameraPreview(c),
        ),
      ),
    );
  }

  @override
  Future<void> stop() async {
    _stopped = true;
    final c = _controller;
    final detector = _detector;
    final mesh = _mesh;
    _controller = null;
    _detector = null;
    _mesh = null;
    try {
      if (c != null) {
        if (c.value.isStreamingImages) await c.stopImageStream();
        await c.dispose();
      }
    } catch (_) {}
    try {
      await _reading;
      await detector?.close();
      await mesh?.close();
    } catch (_) {}
    if (!_out.isClosed) await _out.close();
  }
}
