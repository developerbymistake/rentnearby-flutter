import 'dart:async';

import 'package:get/get.dart';

import '../../../utils/app_toast.dart';
import '../../../utils/keyset_page.dart';
import '../../../utils/paged_list_controller.dart';
import '../../explore/models/explore_models.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/outing_strings.dart';
import '../../plan_limits/item_limit_models.dart';
import '../../social/shared/social_me_controller.dart';
import '../going/people_going_controller.dart';
import '../people_pager.dart';

/// G1 People Near You grid (`GET /trips/people/near`), keyset paged; [cityKey] = the teleport city, null = own district.
class NearPeopleController extends GetxController {
  NearPeopleController({OutingRepository? repository, this.cityKey}) : _repo = repository ?? OutingRepository.instance;

  final OutingRepository _repo;
  final int? cityKey;

  static const int pageSize = 20;

  late final PeoplePager<PersonCard> _pager = PeoplePager<PersonCard>(fetch: _fetch, idOf: (p) => p.userId, onFailure: _fail);

  /// The paged rows, for the scroll trigger and the footer.
  PagedListController<PersonCard> get list => _pager.list;
  RxList<PersonCard> get items => _pager.list.items;
  Rx<PeopleLoad> get state => _pager.state;
  RxBool get loadingMore => _pager.list.loadingMore;
  bool get done => state.value == PeopleLoad.ready && !_pager.list.hasMore;

  /// Set by the screen: 403 `nearMe` shows the Plus sheet and leaves the page.
  Future<void> Function(PlusRequiredData data)? onPlusRequired;

  Worker? _limitsWorker;
  bool? _nearMe;

  Future<void> open() {
    _watchLimits();
    return _pager.first();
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
    if (!isClosed) unawaited(retry());
  }

  @override
  void onClose() {
    _limitsWorker?.dispose();
    _limitsWorker = null;
    _pager.dispose();
    super.onClose();
  }

  Future<void> retry() => _pager.first(force: true);

  /// Next page; a running reload or a finished list makes it a no-op.
  Future<void> loadMore() => _pager.list.loadMore();

  Future<KeysetPage<PersonCard>> _fetch(String? cursor, {bool force = false}) async {
    final r = await _repo.peopleNear(cityKey: cityKey, cursor: cursor, limit: pageSize, force: force || cursor != null);
    return r.toKeysetPage();
  }

  Future<void> _fail(Object error, {required bool next}) async {
    if (error is OutingPlusRequired) {
      _pager.stop();
      await onPlusRequired?.call(error.data);
      return;
    }
    if (error is OutingRateLimited) AppToast.error(OutingStrings.waitMoment);
  }
}
