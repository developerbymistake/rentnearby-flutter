import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// APP-48: the build side of the photo check (packages, permissions, keep rules, native bridge). A missing line shows up here, not on a phone.
String _read(String p) => File(p).readAsStringSync();

void main() {
  test('pubspec has the camera and the pinned ML Kit face packages', () {
    final p = _read('pubspec.yaml');
    expect(RegExp(r'^\s+camera:\s*\^', multiLine: true).hasMatch(p), isTrue);
    for (final pkg in [
      'google_mlkit_face_detection',
      'google_mlkit_face_mesh_detection',
    ]) {
      expect(
        RegExp('^\\s+$pkg:\\s*\\d+\\.\\d+\\.\\d+', multiLine: true).hasMatch(p),
        isTrue,
        reason: '$pkg pinned, not a range',
      );
    }
    expect(p, isNot(contains('mediapipe')));
  });

  test(
    'the manifest asks for camera and location and never requires the hardware',
    () {
      final m = _read('android/app/src/main/AndroidManifest.xml');
      for (final perm in [
        'CAMERA',
        'ACCESS_FINE_LOCATION',
        'ACCESS_COARSE_LOCATION',
      ]) {
        expect(m, contains('android.permission.$perm'));
      }
      expect(
        m,
        matches(RegExp(r'android.hardware.camera"\s+android:required="false"')),
      );
      expect(
        m,
        matches(
          RegExp(r'android.hardware.camera.front"\s+android:required="false"'),
        ),
      );
    },
  );

  test(
    'the Play Integrity library, its keep rule and the native channel are in place',
    () {
      expect(
        _read('android/app/build.gradle.kts'),
        contains('com.google.android.play:integrity'),
      );
      expect(
        _read('android/app/proguard-rules.pro'),
        contains(
          '-keep class com.google.android.play.core.integrity.** { *; }',
        ),
      );
      final main = _read(
        'android/app/src/main/kotlin/com/rentnearby/rentnearby/MainActivity.kt',
      );
      expect(main, contains('IntegrityChannel.register('));
    },
  );

  test(
    'the Dart bridge and the Kotlin channel use the same channel name and method',
    () {
      final kt = _read(
        'android/app/src/main/kotlin/com/rentnearby/rentnearby/IntegrityChannel.kt',
      );
      final dart = _read('lib/features/face/integrity_bridge.dart');
      expect(kt, contains('"bakhli/integrity"'));
      expect(dart, contains('bakhli/integrity'));
      expect(kt, contains('"requestToken"'));
      expect(dart, contains('requestToken'));
    },
  );
}
