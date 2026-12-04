import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../owner_core/ui/owner_ui.dart';
import '../controllers/driver_ready_controller.dart';
import '../strings/driver_ready_strings.dart';

class DriverReadyStrip extends StatelessWidget {
  const DriverReadyStrip({super.key, this.controller, this.onOpen});

  final DriverReadyController? controller;
  final VoidCallback? onOpen;

  static const String route = '/taxi-ready';

  @override
  Widget build(BuildContext context) {
    final ctrl = controller ?? DriverReadyController.to;
    return Obx(() {
      final show = ctrl.missedRings ||
          (ctrl.device.value != null ? ctrl.needsFix : ctrl.hasFailed(DriverReadyAction.report) && !ctrl.isBusy(DriverReadyAction.report));
      if (!show) return const SizedBox.shrink();
      return OwnerCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const ExcludeSemantics(child: Art3D(asset: ListingArt.bell, size: 40, shadowAlpha: 0)),
                Gap.h(12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(DriverReadyStrings.stripTitle, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                      Text(
                        ctrl.missedRings ? DriverReadyStrings.stripMissedBody : DriverReadyStrings.stripBody,
                        style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, height: 1.35, letterSpacing: 0),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Gap.v(8),
            OwnerButton(label: DriverReadyStrings.stripAction, full: true, onTap: onOpen ?? () => Get.toNamed(route)),
          ],
        ),
      );
    });
  }
}
