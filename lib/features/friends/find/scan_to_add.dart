import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../config/error_messages.dart';
import '../../../controllers/auth_controller.dart';
import '../../../utils/app_toast.dart';
import '../../buddy/buddy_navigation.dart';
import '../../buddy/scan/scan_outcome.dart';
import '../../buddy/scan/scan_rules.dart';
import '../../outings/data/outing_errors.dart';
import '../../social/a/social_strings_a.dart';
import '../../social/shared/social_nav.dart';
import '../../social/shared/social_strings.dart';
import '../data/friends_api.dart';
import '../friend_state_store.dart';
import '../models/friend_models.dart';
import 'username_entry_sheet.dart';

enum ScanLookup { opened, own, notFound, tryLater, offline, failed }

/// Find a person by QR or username (`POST /friends/find`) and open their profile, where Add friend lives.
class ScanToAdd {
  const ScanToAdd({
    this.api,
    this.scan = BuddyNavigation.openScan,
    this.typeUsername = UsernameEntrySheet.show,
    this.openTraveller = SocialNav.openTraveller,
  });

  final FriendsApi? api;
  final Future<ScanOutcome?> Function() scan;
  final Future<String?> Function(BuildContext context) typeUsername;
  final void Function(String userId) openTraveller;

  static AuthController? get _auth => Get.isRegistered<AuthController>() ? Get.find<AuthController>() : null;

  Future<void> start(BuildContext context) async {
    final outcome = await scan();
    final String? username;
    final FriendRequestSource source;
    switch (outcome) {
      case null:
        return;
      case ScanFound(username: final u):
        username = u;
        source = FriendRequestSource.qr;
      case ScanTypeInstead():
        if (!context.mounted) return;
        username = await typeUsername(context);
        source = FriendRequestSource.search;
    }
    if (username == null) return;
    await _finish(username, source);
  }

  Future<void> findByUsername(BuildContext context) async {
    final username = await typeUsername(context);
    if (username == null) return;
    await _finish(username, FriendRequestSource.search);
  }

  Future<void> _finish(String username, FriendRequestSource source) async {
    OutingFailure? failure;
    final result = await lookup(username, source: source, onFailure: (f) => failure = f);
    final line = messageOf(result, failure);
    if (line == null) return;
    if (result == ScanLookup.notFound) {
      AppToast.info(line);
    } else {
      AppToast.warning(line);
    }
  }

  Future<ScanLookup> lookup(String raw, {required FriendRequestSource source, void Function(OutingFailure failure)? onFailure}) async {
    final username = ScanRules.normalize(raw);
    if (!ScanRules.isBakhliUsername(username)) return ScanLookup.notFound;
    final me = _auth?.user.value;
    if (me != null && username == me.username) return _own(me.id);
    final r = await (api ?? FriendsApi.instance).find(username, source: source);
    switch (r) {
      case OutingOk<FoundPerson?>(:final value):
        final person = value?.person;
        if (value == null || person == null || person.userId.isEmpty) return ScanLookup.notFound;
        if (me != null && person.userId == me.id) return _own(me.id);
        FriendStateStore.to.fromServer(person.userId, value.friend);
        openTraveller(person.userId);
        return ScanLookup.opened;
      case OutingErr<FoundPerson?>(:final failure):
        onFailure?.call(failure);
        return switch (failure) {
          OutingRateLimited() => ScanLookup.tryLater,
          OutingNotFound() => ScanLookup.notFound,
          OutingOffline() => ScanLookup.offline,
          _ => ScanLookup.failed,
        };
    }
  }

  ScanLookup _own(String myId) {
    openTraveller(myId);
    return ScanLookup.own;
  }

  static String? messageOf(ScanLookup r, [OutingFailure? failure]) => switch (r) {
        ScanLookup.opened || ScanLookup.own => null,
        ScanLookup.notFound => SocialStringsA.noTravellerFound,
        ScanLookup.tryLater => failure == null ? ErrorMessages.limitLine(null) : ErrorMessages.messageFor(failure),
        ScanLookup.offline => SocialStrings.offline,
        ScanLookup.failed => SocialStrings.failed,
      };
}
