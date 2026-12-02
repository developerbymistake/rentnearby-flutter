import 'dart:async';

import 'package:get/get.dart';

import '../../../utils/app_toast.dart';
import '../../explore/models/explore_models.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_strings.dart';
import '../../plan_limits/item_limit_models.dart';
import '../../social/shared/social_me_controller.dart';
import '../going/people_going_controller.dart';

/// G1 People Near You grid (`GET /trips/people/near`), keyset paged; [cityKey] = the teleport city, null = own district.
class NearPeopleController extends GetxController {
  NearPeopleController({OutingRepository? repository, this.cityKey}) : _repo = repository ?? OutingRepository.instance;

  final OutingRepository _repo;
  final int? cityKey;

  static const int pageSize = 20;

  final items = <PersonCard>[].obs;
  final state = PeopleLoad.idle.obs;
  final loadingMore = false.obs;

  /// Set by the screen: 403 `nearMe` shows the Plus sheet and leaves the page.
  Future<void> Function(PlusRequiredData data)? onPlusRequired;

  String? _cursor;
  bool done = false;
  int _seq = 0;
  Worker? _limitsWorker;
  bool? _nearMe;

  Future<void> open() {
    _watchLimits();
    return _reload();
  }

  /// A Plus purchase (or its end) changes what the server answers: reload when the nearMe switch flips.
  void _watchLimits() {
    final me = SocialMeController.maybe;
    if (me == null || _limitsWorker != null) return;
    _nearMe = me.itemLimits.nearMe;
    _limitsWorker = ever(me.me, (_) => onLimitsChanged());
  }

  void onLimitsChanged() {
    final now = SocialMeController.maybe?.itemLimits.nearMe;
    if (now == null || now == _nearMe) return;
    _nearMe = now;
    if (!isClosed) unawaited(_reload(force: true));
  }

  @override
  void onClose() {
    _limitsWorker?.dispose();
    _limitsWorker = null;
    super.onClose();
  }

  Future<void> retry() => _reload(force: true);

  Future<void> _reload({bool force = false}) async {
    final seq = ++_seq;
    state.value = PeopleLoad.loading;
    final r = await _repo.peopleNear(cityKey: cityKey, limit: pageSize, force: force);
    if (seq != _seq || isClosed) return;
    switch (r) {
      case OutingOk<OutingPageOf<PersonCard>>(:final value):
        items.assignAll(value.items);
        _cursor = value.nextCursor;
        done = _cursor == null;
        state.value = PeopleLoad.ready;
      case OutingErr<OutingPageOf<PersonCard>>(:final failure):
        await _fail(failure);
    }
  }

  /// Next page; a running reload or a finished list makes it a no-op.
  Future<void> loadMore() async {
    final cursor = _cursor;
    if (done || cursor == null || loadingMore.value || state.value != PeopleLoad.ready) return;
    loadingMore.value = true;
    final seq = _seq;
    try {
      final r = await _repo.peopleNear(cityKey: cityKey, cursor: cursor, limit: pageSize);
      if (seq != _seq || isClosed) return;
      switch (r) {
        case OutingOk<OutingPageOf<PersonCard>>(:final value):
          final known = items.map((p) => p.userId).toSet();
          items.addAll(value.items.where((p) => known.add(p.userId)));
          _cursor = value.nextCursor;
          done = _cursor == null;
        case OutingErr<OutingPageOf<PersonCard>>(:final failure):
          if (failure is OutingPlusRequired) {
            await _fail(failure);
          } else if (failure is OutingRateLimited) {
            AppToast.error(OutingStrings.waitMoment);
          }
      }
    } finally {
      if (!isClosed) loadingMore.value = false;
    }
  }

  Future<void> _fail(OutingFailure failure) async {
    if (failure is OutingPlusRequired) {
      items.clear();
      done = true;
      _cursor = null;
      state.value = PeopleLoad.idle;
      await onPlusRequired?.call(failure.data);
      return;
    }
    if (failure is OutingRateLimited) AppToast.error(OutingStrings.waitMoment);
    if (items.isNotEmpty) {
      state.value = PeopleLoad.ready;
      return;
    }
    state.value = failure is OutingOffline ? PeopleLoad.offline : PeopleLoad.failed;
  }
}
