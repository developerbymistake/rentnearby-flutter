import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../config/app_routes.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/photo_upload/photo_check.dart';
import '../../../widgets/photo_wait.dart';
import '../../../widgets/photo_permission_dialog.dart';
import '../../taxi/setup/taxi_photo_pick.dart';
import '../../taxi/setup/taxi_setup_controller.dart';
import '../../taxi/setup/taxi_vehicle_screen.dart';
import '../../taxi/taxi_option_sets.dart';
import '../strings/taxi_photo_strings.dart';
import '../taxi_driver_deps.dart';
import '../widgets/taxi_widgets.dart';
import 'taxi_hub_controller.dart';

abstract final class TaxiDisplayPhotoAction {
  // Remove, change or add photos on the photos page; the hub reloads when it closes.
  static Future<void> manage() async {
    if (TaxiSetupController.ensure().displayUploading.value) return;
    await Get.toNamed(AppRoutes.taxiVehicle, arguments: TaxiVehicleScreen.managePhotosArg);
    TaxiHubController.maybe?.reload(force: true);
  }

  // Quick change: the new photo becomes the cover. A full set opens the limit dialog instead of failing the upload.
  static Future<void> change(BuildContext context, {required int photoCount}) async {
    final setup = TaxiSetupController.ensure();
    if (setup.displayUploading.value) return;
    if (photoCount >= TaxiOptionSets.maxPhotos) {
      await _limit(context);
      return;
    }
    final file = await TaxiPhotoPick.pick(context, onDenied: (type) => _denied(context, type));
    if (file == null || !context.mounted) return;
    final bad = await TaxiPhotoPick.reject(file);
    if (bad != null) {
      AppToast.error(bad);
      return;
    }
    while (context.mounted) {
      if (setup.displayUploading.value) return;
      final res = await PhotoWaitOverlay.during(() => setup.uploadDisplayPhoto(file.path));
      if (res != null) {
        AppToast.success(TaxiPhotoStrings.displayUpdated);
        TaxiHubController.maybe?.reload(force: true);
        TaxiDriverDeps.refreshHome().ignore();
        return;
      }
      if (!context.mounted) return;
      if (setup.lastErrorType == TaxiSetupController.photoLimitType) {
        await _limit(context);
        return;
      }
      // The refused line is already shown; the same file would be refused again.
      if (setup.lastErrorType == PhotoCheck.rejectedType) return;
      final retry = await TaxiConfirm.ask(
        context,
        title: TaxiPhotoStrings.uploadFailedTitle,
        body: TaxiPhotoStrings.displayUploadFailedBody,
        confirm: TaxiPhotoStrings.retry,
        cancel: TaxiPhotoStrings.skip,
      );
      if (!retry) return;
    }
  }

  static Future<void> _limit(BuildContext context) async {
    final open = await TaxiConfirm.ask(
      context,
      title: TaxiPhotoStrings.limitTitle,
      body: TaxiPhotoStrings.limitBody(TaxiOptionSets.maxPhotos),
      confirm: TaxiPhotoStrings.managePhotos,
      cancel: TaxiPhotoStrings.cancel,
    );
    if (open) await manage();
  }

  static Future<void> _denied(BuildContext context, String type) async {
    if (!context.mounted) return;
    final ok = await showPhotoPermissionDialog(
      context,
      title: '$type Permission Required',
      body: 'Please enable $type access in your device Settings to add photos.',
      cancelLabel: 'Cancel',
      confirmLabel: 'Open Settings',
    );
    if (ok == true) openAppSettings();
  }
}
