import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mediapipe_face_mesh/mediapipe_face_mesh.dart';

import 'face_capture.dart';
import 'face_challenge.dart';

/// Worker-isolate factory of the mesh pipeline (must be top-level).
Future<FaceMeshInferencePipeline> _createPipeline(FaceMeshModel model) async =>
    FaceMeshInferencePipeline(
      detector: await FaceDetectorProcessor.create(),
      mesh: await FaceMeshProcessor.create(model: model),
    );

class CameraFaceSource implements FaceFrameSource {
  static const ResolutionPreset preset = ResolutionPreset
      .medium; // to measure: picture size against the 1 MiB total

  static const int _nose = 1;
  static const int _edgeA = 234;
  static const int _edgeB = 454;
  static const List<int> _eyeA = [33, 160, 158, 133, 153, 144];
  static const List<int> _eyeB = [362, 385, 387, 263, 373, 380];

  static const Map<DeviceOrientation, int> _deviceDegrees = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  CameraController? _controller;
  CameraDescription? _camera;
  FaceMeshIsolatePipeline? _pipeline;
  final StreamController<FaceSample> _out =
      StreamController<FaceSample>.broadcast();
  final Stopwatch _clock = Stopwatch();
  bool _processing = false;
  bool _stopped = false;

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
        imageFormatGroup: Platform.isIOS
            ? ImageFormatGroup.bgra8888
            : ImageFormatGroup.nv21,
      );
      _controller = controller;
      await controller.initialize();
      _pipeline = await FaceMeshIsolatePipeline.spawn(
        _createPipeline,
        FaceMeshModel.v2,
      );
      if (_stopped) return false;
      _clock.start();
      await controller.startImageStream(_onImage);
      return true;
    } catch (_) {
      await stop();
      return false;
    }
  }

  int? get _rotation {
    final c = _controller;
    final cam = _camera;
    if (c == null || cam == null || !c.value.isInitialized) return null;
    final device = _deviceDegrees[c.value.deviceOrientation];
    if (device == null) return null;
    if (Platform.isIOS) return device;
    return (cam.sensorOrientation + device) % 360;
  }

  bool get _mirror => !Platform.isIOS;

  void _onImage(CameraImage image) {
    final pipeline = _pipeline;
    final rotation = _rotation;
    if (_processing ||
        _stopped ||
        pipeline == null ||
        pipeline.isClosed ||
        pipeline.isBusy ||
        rotation == null)
      return;
    _processing = true;
    unawaited(_read(pipeline, image, rotation));
  }

  Future<void> _read(
    FaceMeshIsolatePipeline pipeline,
    CameraImage image,
    int rotation,
  ) async {
    try {
      final frame = _frameOf(image);
      if (frame == null) return;
      final brightness = _luma(image);
      final result = await pipeline.process(
        frame,
        rotationDegrees: rotation,
        mirrorHorizontal: _mirror,
      );
      if (_stopped || _out.isClosed) return;
      final mesh = result.meshResult;
      _out.add(
        mesh == null
            ? FaceSample.none(
                _clock.elapsedMilliseconds,
                brightness: brightness,
              )
            : _sampleOf(mesh, brightness),
      );
    } catch (_) {
    } finally {
      _processing = false;
    }
  }

  FaceSample _sampleOf(FaceMeshResult mesh, double brightness) {
    final l = mesh.landmarks;
    List<double> p(int i) => [l[i].x, l[i].y, l[i].z];
    final a = l[_edgeA];
    final b = l[_edgeB];
    final w = mesh.imageWidth.toDouble();
    final h = mesh.imageHeight.toDouble();
    double dist(int i, int j) => math
        .sqrt(
          math.pow((l[i].x - l[j].x) * w, 2) +
              math.pow((l[i].y - l[j].y) * h, 2),
        )
        .toDouble();
    double ear(List<int> e) {
      final width = dist(e[0], e[3]);
      return width < 1e-3
          ? 0
          : (dist(e[1], e[5]) + dist(e[2], e[4])) / (2 * width);
    }

    return FaceSample(
      tMs: _clock.elapsedMilliseconds,
      pose: FacePose(nose: p(_nose), left: p(_edgeA), right: p(_edgeB)),
      ear: (ear(_eyeA) + ear(_eyeB)) / 2,
      faceRatio: (b.x - a.x).abs(),
      centerX: (a.x + b.x) / 2,
      centerY: l[_nose].y,
      brightness: brightness,
    );
  }

  FaceMeshFrame? _frameOf(CameraImage image) {
    final planes = image.planes;
    if (planes.isEmpty) return null;
    if (Platform.isIOS) {
      return FaceMeshImage(
        pixels: planes.first.bytes,
        width: image.width,
        height: image.height,
        bytesPerRow: planes.first.bytesPerRow,
        pixelFormat: FaceMeshPixelFormat.bgra,
      );
    }
    if ((image.width & 1) != 0 || (image.height & 1) != 0) return null;
    FaceMeshImagePlane plane(Plane p) => FaceMeshImagePlane(
      bytes: p.bytes,
      bytesPerRow: p.bytesPerRow,
      bytesPerPixel: p.bytesPerPixel,
    );
    if (planes.length == 1) {
      return FaceMeshNv21Image.tryFromSinglePlane(
        bytes: planes[0].bytes,
        width: image.width,
        height: image.height,
        bytesPerRow: planes[0].bytesPerRow,
      );
    }
    if (planes.length == 2) {
      return FaceMeshNv21Image.tryFromYAndInterleavedVuPlanes(
        width: image.width,
        height: image.height,
        yPlane: plane(planes[0]),
        vuPlane: plane(planes[1]),
      );
    }
    return FaceMeshNv21Image.tryFromYuv420Planes(
      width: image.width,
      height: image.height,
      yPlane: plane(planes[0]),
      uPlane: plane(planes[1]),
      vPlane: plane(planes[2]),
    );
  }

  double _luma(CameraImage image) {
    final bytes = image.planes.first.bytes;
    if (bytes.isEmpty) return 128;
    var sum = 0;
    var n = 0;
    for (var i = 0; i < bytes.length; i += 97) {
      sum += bytes[i];
      n++;
    }
    return sum / n;
  }

  @override
  Future<Uint8List?> takePicture() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || c.value.isTakingPicture)
      return null;
    try {
      final file = await c.takePicture();
      final bytes = await file.readAsBytes();
      try {
        await File(file.path).delete();
      } catch (_) {}
      return bytes;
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
    final p = _pipeline;
    _controller = null;
    _pipeline = null;
    try {
      if (c != null) {
        if (c.value.isStreamingImages) await c.stopImageStream();
        await c.dispose();
      }
    } catch (_) {}
    try {
      await p?.close();
    } catch (_) {}
    if (!_out.isClosed) await _out.close();
  }
}
