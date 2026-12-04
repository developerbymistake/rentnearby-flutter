import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_strings.dart';
import '../widgets/social_section_card.dart';
import 'notification_switches.dart';
import 'settings_controller.dart';
import 'settings_parts.dart';
import 'settings_strings.dart';

/// P9: the notification switches on the existing screen (`/notification-settings`).
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  static const Key loadingKey = ValueKey('notification_settings_loading');
  static const Key errorKey = ValueKey('notification_settings_error');

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  late final String _tag = 'notify-settings-${identityHashCode(this)}';
  late final SocialSettingsController c = Get.put(SocialSettingsController(), tag: _tag);

  @override
  void initState() {
    super.initState();
    SocialMeController.maybe?.refreshQuiet();
  }

  @override
  void dispose() {
    Get.delete<SocialSettingsController>(tag: _tag);
    super.dispose();
  }

  Widget _state() {
    final me = SocialMeController.maybe;
    if (me != null && me.failed.value && !me.loading.value) {
      return PlainCard(
        key: NotificationSettingsScreen.errorKey,
        padding: EdgeInsets.zero,
        margin: DS.gapInsets(l: 20, t: 20, r: 20),
        child: SizedBox(width: double.infinity, child: SettingsLoadError(title: SocialStrings.failed, retryLabel: SocialStrings.retry, onRetry: me.load)),
      );
    }
    return Padding(
      key: NotificationSettingsScreen.loadingKey,
      padding: DS.gapInsets(l: 16, t: 20, r: 16),
      child: Column(
        children: [
          for (var i = 0; i < 5; i++) ...[if (i > 0) Gap.v(12), SkeletonBox(height: DS.s(44), borderRadius: DS.circular(14))],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BuddyPage(
      title: SettingsStrings.notifyTitle,
      header: const PlainHeader(title: SettingsStrings.notifyTitle),
      body: Obx(() {
        final p = SocialMeController.maybe?.me.value?.profile;
        if (p == null) return _state();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledRowsSection(children: NotificationSwitches.rows(context, c, p)),
            NotificationSwitches.footer(),
          ],
        );
      }),
    );
  }
}
