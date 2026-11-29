import 'package:get/get.dart';

import '../../../buddy/buddies/data/buddies_api.dart';
import '../../../buddy/buddies/models/buddy_models.dart';
import '../../shared/data/follow_api.dart';
import '../../shared/social_live.dart';
import '../../shared/social_me_controller.dart';
import '../people/people_controller.dart';
import 'people_paging.dart';

/// Close friends = the My Buddies list; caps and rules stay on the server.
class CloseFriendsController extends GetxController {
  CloseFriendsController({this.api = const FollowApi(), this.buddiesApi = const BuddiesApi()});

  final FollowApi api;
  final BuddiesApi buddiesApi;

  final friends = PeopleList<BuddyItem>();
  final _workers = <Worker>[];

  @override
  void onInit() {
    super.onInit();
    load();
    _workers.add(ever<int>(SocialLive.followers, (_) => load()));
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    super.onClose();
  }

  Future<void> load({bool more = false}) => PeoplePaging.load<BuddyItem, BuddyList>(
        friends,
        (c) => buddiesApi.buddies(cursor: c),
        (BuddyList v) => (items: v.items, cursor: v.nextCursor, total: v.count),
        more: more,
      );

  Future<String?> remove(String userId) async {
    if (!friends.items.any((b) => b.userId == userId)) return null;
    final restore = PeoplePaging.removeRow(friends, (b) => b.userId == userId);
    final r = await api.removeBuddy(userId);
    if (r.isOk) {
      SocialMeController.maybe?.refreshQuiet();
      return null;
    }
    restore();
    return PeoplePaging.message(r);
  }

  void onBlocked(String userId) {
    friends.items.removeWhere((b) => b.userId == userId);
    SocialMeController.maybe?.refreshQuiet();
  }
}
