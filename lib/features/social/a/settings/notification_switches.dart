import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/widgets/buddy_snack.dart';
import '../../shared/social_models.dart';
import '../social_strings_a.dart';
import 'settings_controller.dart';

abstract final class NotificationSwitches {
  static const Key nearbyKey = ValueKey('settings_notify_nearby');

  static Future<void> _set(BuildContext context, SocialSettingsController c, String key, Object value) async {
    final error = await c.updatePrivacy(key, value);
    if (error != null && context.mounted) BuddySnack.show(context, error, danger: true);
  }

  static Widget _switch(BuildContext context, SocialSettingsController c, String key, bool value, {Key? switchKey}) => Obx(() => Switch3D(
        key: switchKey,
        tone: ListingTone.indigo,
        value: value,
        semanticsLabel: key,
        onChanged: c.busy.contains(key) ? null : (v) => _set(context, c, key, v),
      ));

  static List<Widget> rows(BuildContext context, SocialSettingsController c, MyProfile p) => [
        IconRow3D(art: ListingArt.speechBalloon, title: SocialStringsA.notifyMessages, trailing: _switch(context, c, 'notifyMessages', p.notifyMessages)),
        IconRow3D(art: ListingArt.bell, title: SocialStringsA.notifyFollows, divider: true, trailing: _switch(context, c, 'notifyFollows', p.notifyFollows)),
        IconRow3D(art: ListingArt.luggage, title: SocialStringsA.notifyTrips, divider: true, trailing: _switch(context, c, 'notifyFollowedTrips', p.notifyFollowedTrips)),
        IconRow3D(
          art: ListingArt.roundPushpin,
          title: SocialStringsA.notifyNearbyTrips,
          divider: true,
          trailing: _switch(context, c, 'notifyNearbyTrips', p.notifyNearbyTrips, switchKey: nearbyKey),
        ),
      ];
}
