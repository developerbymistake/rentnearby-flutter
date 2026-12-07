import 'package:get/get.dart';

import '../buddy/shared/buddy_result.dart';
import '../outings/models/outing_inbox_models.dart';
import '../social/shared/data/social_me_api.dart';
import '../social/shared/social_me_controller.dart';

enum ViewsLoad { loading, ready, offline, failed }

/// PV1 / PV2: `GET /social/profile-views?cursor`. A free answer has only `viewedAt` per row (no person on the phone).
class ProfileViewsController extends GetxController {
  ProfileViewsController({SocialMeApi api = const SocialMeApi()}) : _api = api;

  final SocialMeApi _api;

  final state = ViewsLoad.loading.obs;
  final rows = <ProfileViewRow>[].obs;
  final count = 0.obs;
  final plus = false.obs;
  final loadingMore = false.obs;
  String? _cursor;
  int _gen = 0;

  bool get hasMore => _cursor != null;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    final gen = ++_gen;
    if (rows.isEmpty) state.value = ViewsLoad.loading;
    final r = await _api.profileViews();
    if (gen != _gen) return;
    switch (r) {
      case BuddyOk<ProfileViews>(:final value):
        _apply(value, more: false);
      case BuddyOffline():
        if (rows.isEmpty) state.value = ViewsLoad.offline;
      default:
        if (rows.isEmpty) state.value = ViewsLoad.failed;
    }
  }

  Future<void> loadMore() async {
    final cursor = _cursor;
    if (cursor == null || loadingMore.value) return;
    final gen = _gen;
    loadingMore.value = true;
    final r = await _api.profileViews(cursor: cursor);
    loadingMore.value = false;
    if (gen != _gen) return;
    if (r case BuddyOk<ProfileViews>(:final value)) _apply(value, more: true);
  }

  void _apply(ProfileViews v, {required bool more}) {
    count.value = v.count;
    SocialMeController.maybe?.applyProfileViews(v.count);
    plus.value = v.plus;
    if (more) {
      rows.addAll(v.items);
    } else {
      rows.assignAll(v.items);
    }
    _cursor = v.nextCursor;
    state.value = ViewsLoad.ready;
  }
}
