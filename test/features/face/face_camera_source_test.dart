import 'dart:typed_data';
import 'dart:ui';

import 'package:bakhli/features/face/face_camera_source.dart';
import 'package:bakhli/features/face/face_challenge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_face_mesh_detection/google_mlkit_face_mesh_detection.dart';

Face face(double width, {double? yaw = 0, double? leftEye, double? rightEye}) =>
    Face(
      boundingBox: Rect.fromLTWH(120, 200, width, width),
      landmarks: const {},
      contours: const {},
      headEulerAngleY: yaw,
      leftEyeOpenProbability: leftEye,
      rightEyeOpenProbability: rightEye,
    );

FaceMesh mesh(List<FaceMeshPoint> points) => FaceMesh(
  boundingBox: const Rect.fromLTWH(100, 100, 200, 200),
  points: points,
  triangles: const [],
  contours: const {},
);

void main() {
  test('one face gives turn, eyes and position of the upright frame', () {
    final s = CameraFaceSource.sampleOf(
      [face(240, yaw: 18, leftEye: 0.8, rightEye: 0.6)],
      tMs: 7,
      width: 480,
      height: 720,
      brightness: 100,
    );
    expect(s.hasFace, isTrue);
    expect(s.yaw, 18);
    expect(s.eyeOpen, closeTo(0.7, 1e-9));
    expect(s.faceRatio, 0.5);
    expect(s.centerX, 0.5);
    expect(s.centerY, closeTo(320 / 720, 1e-9));
  });

  test(
    'no face, two faces or no angle is no face; unknown eyes are marked',
    () {
      FaceSample of(List<Face> f) => CameraFaceSource.sampleOf(
        f,
        tMs: 0,
        width: 480,
        height: 720,
        brightness: 100,
      );
      expect(of(const []).hasFace, isFalse);
      expect(of([face(240), face(100)]).hasFace, isFalse);
      expect(of([face(100, yaw: null)]).hasFace, isFalse);
      expect(of([face(100)]).eyeOpen, lessThan(0));
    },
  );

  test('the sample carries the frame shape, face count and tracking', () {
    final s = CameraFaceSource.sampleOf(
      [face(240), face(100)],
      tMs: 0,
      width: 480,
      height: 720,
      brightness: 100,
    );
    expect(s.faces, 2);
    expect(s.aspect, closeTo(2 / 3, 1e-9));
  });

  test('the light is read from the same area in the sensor buffer', () {
    const box = Rect.fromLTRB(0.1, 0.2, 0.4, 0.7);
    expect(CameraFaceSource.rawRegion(box, 0), box);
    Offset upright(Offset raw, int rotation) => switch (rotation) {
      90 => Offset(1 - raw.dy, raw.dx),
      180 => Offset(1 - raw.dx, 1 - raw.dy),
      _ => Offset(raw.dy, 1 - raw.dx),
    };
    for (final rotation in [90, 180, 270]) {
      final raw = CameraFaceSource.rawRegion(box, rotation);
      final back = Rect.fromPoints(
        upright(raw.topLeft, rotation),
        upright(raw.bottomRight, rotation),
      );
      expect(back.left, closeTo(box.left, 1e-9), reason: '$rotation');
      expect(back.top, closeTo(box.top, 1e-9), reason: '$rotation');
      expect(back.right, closeTo(box.right, 1e-9), reason: '$rotation');
      expect(back.bottom, closeTo(box.bottom, 1e-9), reason: '$rotation');
    }
    final plane = Uint8List(8 * 4);
    for (var y = 0; y < 4; y++) {
      plane.fillRange(y * 8 + 4, y * 8 + 8, 200);
    }
    double read(Rect region) => CameraFaceSource.lumaOf(
      plane,
      width: 8,
      height: 4,
      bytesPerRow: 8,
      region: region,
    );
    expect(read(const Rect.fromLTRB(0.5, 0, 1, 1)), 200);
    expect(read(const Rect.fromLTRB(0, 0, 0.5, 1)), 0);
  });

  test('the mesh points keep the depth ratio the server reads', () {
    final p = CameraFaceSource.poseOf([
      mesh([
        FaceMeshPoint(index: 1, x: 200, y: 200, z: -80),
        FaceMeshPoint(index: 234, x: 120, y: 190, z: 20),
        FaceMeshPoint(index: 454, x: 280, y: 190, z: 20),
      ]),
    ])!;
    final ear = (p.right[0] - p.left[0]).abs();
    expect(
      ((p.left[2] + p.right[2]) / 2 - p.nose[2]) / ear,
      closeTo(100 / 160, 1e-9),
    );
    expect(CameraFaceSource.poseOf(const []), isNull);
    expect(CameraFaceSource.poseOf([mesh(const [])]), isNull);
  });
}
