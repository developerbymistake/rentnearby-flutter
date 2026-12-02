import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../utils/app_toast.dart';
import '../../../plan_limits/plus_gate.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import 'settings_controller.dart';
import 'settings_parts.dart';
import 'settings_strings.dart';

/// P9 switches (`PUT /social/me/privacy`). The two Plus rows show the Plus tag for a free user: a tap opens the Plus
/// sheet and the switch stays off.
abstract final class NotificationSwitches {
  static const Key messagesKey = ValueKey('settings_notify_messages');
  static const Key friendsKey = ValueKey('settings_notify_friends');
  static const Key plansKey = ValueKey('settings_notify_plans');
  static const Key nearbyKey = ValueKey('settings_notify_nearby');
  static const Key viewsKey = ValueKey('settings_notify_views');

  static Future<void> _set(SocialSettingsController c, String key, bool value) async {
    final error = await c.updatePrivacy(key, value);
    if (error != null) AppToast.error(error);
  }

  static Widget _switch(SocialSettingsController c, String key, bool server, {required Key switchKey, String? label, VoidCallback? locked}) {
    if (locked != null) {
      return Switch3D(key: switchKey, tone: ListingTone.indigo, value: false, semanticsLabel: label ?? key, onChanged: (_) => locked());
    }
    return Obx(() => Switch3D(
          key: switchKey,
          tone: ListingTone.indigo,
          value: c.valueOf<bool>(key, server),
          semanticsLabel: label ?? key,
          onChanged: c.busy.contains(key) ? null : (v) => _set(c, key, v),
        ));
  }

  static List<Widget> rows(BuildContext context, SocialSettingsController c, MyProfile p) {
    final me = SocialMeController.maybe;
    final plus = me?.plus.isPlus ?? false;
    final views = me?.itemLimits.profileViews ?? plus;
    final near = me?.itemLimits.nearMe ?? plus;
    VoidCallback? gate(bool allowed, String feature) => allowed ? null : () => PlusGate.show(context, feature);
    final nearLock = gate(near, PlusFeatures.nearMe);
    final viewsLock = gate(views, PlusFeatures.profileViews);
    return [
      IconRow3D(
        art: ListingArt.speechBalloon,
        title: SettingsStrings.notifyMessages,
        trailing: _switch(c, 'notifyMessages', p.notifyMessages, switchKey: messagesKey, label: SettingsStrings.notifyMessages),
      ),
      IconRow3D(
        art: ListingArt.bell,
        title: SettingsStrings.notifyFriends,
        subtitle: SettingsStrings.notifyFriendsLine,
        divider: true,
        trailing: _switch(c, 'notifyFriends', p.notifyFriends, switchKey: friendsKey, label: SettingsStrings.notifyFriends),
      ),
      IconRow3D(
        art: ListingArt.luggage,
        title: SettingsStrings.notifyPlans,
        subtitle: SettingsStrings.notifyPlansLine,
        divider: true,
        trailing: _switch(c, 'notifyPlanUpdates', p.notifyPlanUpdates, switchKey: plansKey, label: SettingsStrings.notifyPlans),
      ),
      IconRow3D(
        art: ListingArt.hotSprings,
        title: SettingsStrings.notifyNear,
        subtitleChild: RowSubLine(text: SettingsStrings.notifyNearLine, plusTag: nearLock != null),
        divider: true,
        onTap: nearLock,
        trailing: _switch(c, 'notifyNearbyTrips', p.notifyNearbyTrips, switchKey: nearbyKey, label: SettingsStrings.notifyNear, locked: nearLock),
      ),
      IconRow3D(
        art: ListingArt.search,
        title: SettingsStrings.notifyViews,
        subtitleChild: RowSubLine(text: SettingsStrings.notifyViewsLine, plusTag: viewsLock != null),
        divider: true,
        onTap: viewsLock,
        trailing: _switch(c, 'notifyProfileViews', p.notifyProfileViews, switchKey: viewsKey, label: SettingsStrings.notifyViews, locked: viewsLock),
      ),
    ];
  }

  static Widget footer() => Padding(
        padding: DS.gapInsets(l: 28, t: 12, r: 28),
        child: Text(SettingsStrings.notifyFooter, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
      );
}
