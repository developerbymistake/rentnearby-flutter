import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:toastification/toastification.dart';
import 'config/app_theme.dart';
import 'design/design.dart';
import 'config/app_routes.dart';
import 'controllers/app_version_controller.dart';
import 'controllers/auth_controller.dart';
import 'controllers/tab_config_controller.dart';
import 'repositories/config_repository.dart';
import 'services/api_service.dart';
import 'services/deep_link_service.dart';
import 'services/map_pause_observer.dart';
import 'services/notification_service.dart';
import 'services/screen_guard.dart';
import 'services/storage_service.dart';
import 'services/top_route_observer.dart';
import 'services/tour_dismiss_observer.dart';
import 'utils/app_toast.dart';
import 'config/app_frame.dart';
import 'features/owner_core/data/owner_cache.dart';
import 'features/trip/utils/trip_spots_cache.dart';
import 'widgets/global_location_gates.dart';
import 'widgets/soft_update_dialog.dart';
import 'widgets/tour_host.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  DS.applyApproved();
  ScreenGuard.instance.start();
  PaintingBinding.instance.imageCache
    ..maximumSizeBytes = 100 << 20
    ..maximumSize = 300;
  await GetStorage.init();
  await OwnerCache.init();
  await TripSpotsCache.init();
  await StorageService.init();
  ApiService.init();
  await Firebase.initializeApp();
  final installed = await AppVersionController.readInstalledVersion();

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  ));
  await AppFrame.applyOrientation();

  Get.put(ConfigRepository(), permanent: true);
  Get.put(TabConfigController(), permanent: true);
  Get.put(NotificationService(), permanent: true);
  Get.put(AuthController(), permanent: true);
  Get.put(
    AppVersionController(installedBuild: installed.build, installedVersionName: installed.name),
    permanent: true,
  );
  AppVersionController.to.softDialogBuilder = (_) => const SoftUpdateDialog();
  Get.put(DeepLinkService(), permanent: true);
  unawaited(DeepLinkService.to.init());

  WidgetsBinding.instance.addObserver(GlobalLocationGates.backGuard);

  runApp(const BakhliApp());
}

class BakhliApp extends StatelessWidget {
  const BakhliApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Bakhli',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      scrollBehavior: const AppScrollBehavior(),
      popGesture: true,
      initialRoute: AppRoutes.splash,
      getPages: AppRoutes.routes,
      customTransition: TemplateTransition(),
      transitionDuration: templateTransitionDuration,
      navigatorObservers: [MapPauseObserver(), TourDismissObserver(), TopRouteObserver()],
      builder: (context, child) => ToastificationWrapper(
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: AppFrame.minTextScale,
          maxScaleFactor: AppFrame.maxTextScale,
          child: Stack(
            fit: StackFit.expand,
            children: [
              GlobalLocationGates(
                child: Stack(
                  children: [
                    Positioned.fill(child: Builder(builder: (context) => AppFrame.capWidth(context, child!))),
                    const TourHost(),
                  ],
                ),
              ),
              Overlay(key: AppToast.overlayKey),
            ],
          ),
        ),
      ),
    );
  }
}
