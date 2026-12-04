import 'package:get/get.dart';
import '../controllers/auth_controller.dart';

/// The report pages have the new look for travellers only.
abstract final class ReportAudience {
  static bool get owner => Get.isRegistered<AuthController>() && Get.find<AuthController>().isOwner;
}
