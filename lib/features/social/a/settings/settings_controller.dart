import 'package:get/get.dart';

import '../../../buddy/shared/buddy_result.dart';
import '../../shared/data/social_me_api.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';

/// `messagePolicy` values of `PUT /social/me/privacy` (OutingRules.messagePolicies).
abstract final class MessagePolicies {
  static const String everyone = 'Everyone';
  static const String friends = 'Friends';
  static const List<String> all = [everyone, friends];

  static String of(String raw) => raw == friends ? friends : everyone;
}

/// P8 / P9 / P10 writes: every switch flips at once (a pending value), the server answer replaces it, a refusal rolls back.
class SocialSettingsController extends GetxController {
  SocialSettingsController({SocialMeApi api = const SocialMeApi()}) : _api = api;

  final SocialMeApi _api;
  final busy = <String>{}.obs;
  final pending = <String, Object>{}.obs;

  MyProfile? get profile => SocialMeController.maybe?.profile;

  T valueOf<T extends Object>(String key, T server) {
    final v = pending[key];
    return v is T ? v : server;
  }

  Future<String?> updatePrivacy(String key, Object value) async {
    if (busy.contains(key)) return null;
    busy.add(key);
    pending[key] = value;
    try {
      final r = await _api.updatePrivacy({key: value});
      switch (r) {
        case BuddyOk(:final value):
          SocialMeController.maybe?.applyProfile(value);
          return null;
        case BuddyRefused(:final message):
          return message ?? SocialStrings.failed;
        case BuddyOffline():
          return SocialStrings.offline;
        case BuddyFailed():
          return SocialStrings.failed;
      }
    } finally {
      pending.remove(key);
      busy.remove(key);
    }
  }

  static const String badgeKey = 'plusBadge';

  Future<String?> setPlusBadge(bool show) async {
    final me = SocialMeController.maybe;
    if (me == null || busy.contains(badgeKey)) return null;
    final was = me.plus.showBadge;
    busy.add(badgeKey);
    me.applyPlusBadge(show);
    try {
      final r = await _api.setPlusBadge(show);
      if (r.isOk) return null;
      me.applyPlusBadge(was);
      return switch (r) {
        BuddyOffline() => SocialStrings.offline,
        _ => SocialStrings.failed,
      };
    } finally {
      busy.remove(badgeKey);
    }
  }
}
