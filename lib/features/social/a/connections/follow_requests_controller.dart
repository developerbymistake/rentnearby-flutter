import 'package:get/get.dart';

import '../../../buddy/shared/buddy_result.dart';
import '../../shared/data/follow_api.dart';
import '../../shared/social_live.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../people/people_controller.dart';
import 'people_paging.dart';

class FollowRequestsController extends GetxController {
  FollowRequestsController({String tab = SocialNav.tabReceived, this.api = const FollowApi()}) : initialTab = tab;

  static const List<String> tabs = [SocialNav.tabReceived, SocialNav.tabSent];

  final FollowApi api;
  final String initialTab;

  late final selected = (tabs.contains(initialTab) ? tabs.indexOf(initialTab) : 0).obs;
  final received = PeopleList<PersonRow>();
  final sent = PeopleList<PersonRow>();
  final _workers = <Worker>[];

  bool get onReceived => selected.value == 0;

  @override
  void onInit() {
    super.onInit();
    refreshAll();
    _workers.add(ever<int>(SocialLive.followRequests, (_) => loadReceived()));
    _workers.add(ever<(String, bool, bool)?>(SocialLive.followChange, (e) {
      if (e == null) return;
      if (e.$3) {
        loadSent();
      } else {
        PeoplePaging.removeRow(sent, (r) => r.person.userId == e.$1);
      }
    }));
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    super.onClose();
  }

  void select(int i) {
    if (i < 0 || i >= tabs.length) return;
    selected.value = i;
  }

  Future<void> refreshAll() => Future.wait([loadReceived(), loadSent()]);

  Future<void> loadCurrent({bool more = false}) => onReceived ? loadReceived(more: more) : loadSent(more: more);

  Future<void> loadReceived({bool more = false}) async {
    final page = await PeoplePaging.load(received, (c) => api.requests(cursor: c), PeoplePaging.rows, more: more);
    if (page != null && !more) SocialMeController.maybe?.applyFollowRequests(page.total);
  }

  Future<void> loadSent({bool more = false}) async => PeoplePaging.load<PersonRow, PeoplePage>(sent, (c) => api.sentRequests(cursor: c), PeoplePaging.rows, more: more);

  Future<String?> answer(String userId, {required bool accept}) async {
    if (!received.items.any((r) => r.person.userId == userId)) return null;
    final restore = PeoplePaging.removeRow(received, (r) => r.person.userId == userId);
    final r = accept ? await api.acceptRequest(userId) : await api.declineRequest(userId);
    if (r.isOk || (r is BuddyRefused && r.statusCode == 404)) {
      SocialMeController.maybe?.applyFollowRequests(received.total.value);
      if (accept) {
        SocialLive.followers.value++;
        SocialMeController.maybe?.refreshQuiet();
      }
      return null;
    }
    restore();
    return PeoplePaging.message(r);
  }

  /// Same call as tapping Requested on the profile; a 404 means it is already gone.
  Future<String?> cancel(String userId) async {
    if (!sent.items.any((r) => r.person.userId == userId)) return null;
    final restore = PeoplePaging.removeRow(sent, (r) => r.person.userId == userId);
    final r = await api.unfollow(userId);
    if (r.isOk || (r is BuddyRefused && r.statusCode == 404)) {
      SocialLive.followChange.trigger((userId, false, false));
      return null;
    }
    restore();
    return PeoplePaging.message(r);
  }

  void onBlocked(String userId) {
    received.items.removeWhere((r) => r.person.userId == userId);
    sent.items.removeWhere((r) => r.person.userId == userId);
    SocialMeController.maybe?.refreshQuiet();
  }
}
