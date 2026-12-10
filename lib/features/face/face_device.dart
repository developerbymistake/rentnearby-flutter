import 'package:geolocator/geolocator.dart';
import 'package:get_storage/get_storage.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

enum FaceAccess { granted, denied, blocked }

class FaceFix {
  const FaceFix({
    required this.lat,
    required this.lon,
    required this.accuracy,
    required this.mock,
  });

  final double lat;
  final double lon;
  final double accuracy;
  final bool mock;

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lon': lon,
    'accuracy': accuracy,
    'mock': mock,
  };
}

abstract class FaceDevice {
  Future<bool> gpsOn();
  Future<FaceAccess> locationAccess({bool ask = false});
  Future<FaceAccess> cameraAccess({bool ask = false});

  Future<FaceFix?> fix();
  Future<String> deviceId();
  Future<void> openAppSettings();
  Future<void> openLocationSettings();
}

class PhoneFaceDevice implements FaceDevice {
  const PhoneFaceDevice();

  static const String _idKey = 'face_device_id';
  static const Duration fixLimit = Duration(seconds: 12);
  static const double accuracyMax =
      5000; // server FaceRules: 0 < accuracy <= 5000 m

  @override
  Future<bool> gpsOn() => Geolocator.isLocationServiceEnabled();

  @override
  Future<FaceAccess> locationAccess({bool ask = false}) async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied && ask)
        p = await Geolocator.requestPermission();
      return switch (p) {
        LocationPermission.always ||
        LocationPermission.whileInUse => FaceAccess.granted,
        LocationPermission.deniedForever => FaceAccess.blocked,
        _ => FaceAccess.denied,
      };
    } catch (_) {
      return FaceAccess.denied;
    }
  }

  @override
  Future<FaceAccess> cameraAccess({bool ask = false}) async {
    try {
      var s = await Permission.camera.status;
      if (!s.isGranted && !s.isPermanentlyDenied && ask)
        s = await Permission.camera.request();
      if (s.isGranted) return FaceAccess.granted;
      return s.isPermanentlyDenied ? FaceAccess.blocked : FaceAccess.denied;
    } catch (_) {
      return FaceAccess.denied;
    }
  }

  @override
  Future<FaceFix?> fix() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: fixLimit,
        ),
      );
      if (p.accuracy <= 0 ||
          p.accuracy > accuracyMax ||
          (p.latitude == 0 && p.longitude == 0))
        return null;
      return FaceFix(
        lat: p.latitude,
        lon: p.longitude,
        accuracy: p.accuracy,
        mock: p.isMocked,
      );
    } catch (_) {
      return null;
    }
  }

  /// A random id made once per install and kept; it is the only id the phone sends (hashed by the server).
  @override
  Future<String> deviceId() async {
    final box = GetStorage();
    final saved = box.read<String>(_idKey);
    if (saved != null && saved.isNotEmpty) return saved;
    final id = const Uuid().v4();
    await box.write(_idKey, id);
    return id;
  }

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
