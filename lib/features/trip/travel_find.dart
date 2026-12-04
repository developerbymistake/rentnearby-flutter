import 'package:get/get.dart';

import '../../config/app_routes.dart';
import '../../controllers/auth_controller.dart';

class TravelCity {
  const TravelCity({required this.name, required this.lat, required this.lng});

  final String name;
  final double lat;
  final double lng;

  Map<String, dynamic> toArgs() => {'cityName': name, 'lat': lat, 'lng': lng};

  static TravelCity? from(Object? args) {
    if (args is! Map) return null;
    final name = args['cityName'];
    final lat = args['lat'];
    final lng = args['lng'];
    if (name is! String || name.trim().isEmpty || lat is! num || lng is! num) return null;
    if (lat.abs() > 90 || lng.abs() > 180) return null;
    return TravelCity(name: name.trim(), lat: lat.toDouble(), lng: lng.toDouble());
  }
}

abstract final class TravelFind {
  static bool Function(String route) allowed = _allowed;
  static Future<void> Function(String route, Map<String, dynamic> args) open = _open;

  static bool get staysOn => allowed(AppRoutes.stayBrowse);

  static bool get taxiOn => allowed(AppRoutes.taxiBrowse);

  static Future<void> stay({required String cityName, required double lat, required double lng}) async {
    if (!staysOn) return;
    await open(AppRoutes.stayBrowse, TravelCity(name: cityName, lat: lat, lng: lng).toArgs());
  }

  static Future<void> taxi({required String cityName, required double lat, required double lng}) async {
    if (!taxiOn) return;
    await open(AppRoutes.taxiBrowse, TravelCity(name: cityName, lat: lat, lng: lng).toArgs());
  }

  static void reset() {
    allowed = _allowed;
    open = _open;
  }

  static bool _allowed(String route) => !Get.isRegistered<AuthController>() || Get.find<AuthController>().canOpenRoute(route);

  static Future<void> _open(String route, Map<String, dynamic> args) async {
    await Get.toNamed<void>(route, arguments: args);
  }
}
