import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import '../design/design.dart';
import '../design/extra/chat_kit.dart';
import '../design/extra/ext_notifications.dart';
import '../features/owner_core/ui/owner_ui.dart';
import '../services/notification_service.dart';

class NotificationOffBanner extends StatefulWidget {
  const NotificationOffBanner({super.key, this.isDenied, this.openSettings, this.body = enquiriesBody, this.owner = false});

  final Future<bool> Function()? isDenied;
  final Future<void> Function()? openSettings;
  final String body;

  /// The owner tabs' white card with a full-width blue button.
  final bool owner;

  static const String title = 'Turn on notifications';
  static const String enquiriesBody = 'You will miss new enquiries until notifications are on.';
  static const String requestsBody = 'You will miss new requests until notifications are on.';
  static const String leadsBody = 'You will miss new leads until notifications are on.';
  static const String travellerBody = 'You will miss replies and plan updates until notifications are on.';
  static const String action = 'Open settings';

  @override
  State<NotificationOffBanner> createState() => _NotificationOffBannerState();
}

class _NotificationOffBannerState extends State<NotificationOffBanner> with WidgetsBindingObserver {
  bool _denied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<bool> _ask() async {
    final custom = widget.isDenied;
    if (custom != null) return custom();
    return Get.isRegistered<NotificationService>() ? await NotificationService.to.isPermissionDenied() : false;
  }

  Future<void> _check() async {
    var denied = false;
    try {
      denied = await _ask();
    } catch (_) {}
    if (mounted && denied != _denied) setState(() => _denied = denied);
  }

  Future<void> _open() async {
    final custom = widget.openSettings;
    if (custom != null) {
      await custom();
    } else {
      await ph.openAppSettings();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_denied) return const SizedBox.shrink();
    if (widget.owner) return _ownerCard();
    return NotificationBannerCard3D(
      art: NotificationLook.bell,
      title: NotificationOffBanner.title,
      body: widget.body,
      actionLabel: NotificationOffBanner.action,
      onAction: _open,
    );
  }

  Widget _ownerCard() => OwnerCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(child: Art3D(asset: NotificationLook.bell, size: 40)),
                Gap.h(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(NotificationOffBanner.title, style: Ink3D.text(14.5, FontWeight.w700, Ink3D.title, height: 20 / 14.5)),
                      Text(widget.body, style: Ink3D.text(12.5, FontWeight.w500, Ink3D.grey, height: 18 / 12.5)),
                    ],
                  ),
                ),
              ],
            ),
            Gap.v(10),
            OwnerButton(label: NotificationOffBanner.action, full: true, onTap: _open),
          ],
        ),
      );
}
