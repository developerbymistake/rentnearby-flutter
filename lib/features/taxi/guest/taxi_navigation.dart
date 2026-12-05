import 'package:get/get.dart';
import '../../../config/app_routes.dart';

class TaxiNavigation {
  static Future<void>? openDetail(String id, {int? matchedFare, String? matchedToName, String? whatsAppMessage}) =>
      Get.toNamed(
        AppRoutes.taxiDetail,
        arguments: {
          'id': id,
          'matchedFare': ?matchedFare,
          'matchedToName': ?matchedToName,
          'whatsAppMessage': ?whatsAppMessage,
        },
      );
}
