import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../owner_core/ui/owner_ui.dart';
import 'controllers/driver_ready_controller.dart';
import 'controllers/driver_requests_controller.dart';
import 'strings/driver_requests_strings.dart';
import 'widgets/driver_requests_body.dart';

class DriverRequestsScreen extends StatelessWidget {
  const DriverRequestsScreen({
    super.key,
    this.controller,
    this.onOpenOffer,
    this.onBack,
    this.ready,
    this.onOpenReady,
    this.tick = const Duration(seconds: 1),
  });

  final DriverRequestsController? controller;
  final DriverReadyController? ready;
  final VoidCallback? onOpenReady;
  final void Function(String offerId)? onOpenOffer;
  final VoidCallback? onBack;
  final Duration tick;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: OwnerUi.headerFill,
      body: OwnerPlainFrame(
        title: DriverRequestsStrings.title,
        subtitle: DriverRequestsStrings.subtitle,
        onBack: onBack ?? () => Get.back(),
        showIcons: false,
        child: DriverRequestsBody(
          flat: true,
          controller: controller,
          ready: ready,
          onOpenReady: onOpenReady,
          onOpenOffer: onOpenOffer,
          tick: tick,
        ),
      ),
    );
  }
}
