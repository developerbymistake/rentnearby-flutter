import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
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
import '../people_pager.dart';
import 'people_filters.dart';

enum PeopleLoad { idle, loading, ready, failed, offline }

/// S9 people going to a city (`GET /trips/people`): keyset paged for Plus; free = open cards + a locked count and no cursor.
/// Advanced filters are sent only while `itemLimits.peopleSearch` is on; a change of that switch reloads.
class PeopleGoingController extends GetxController {
  PeopleGoingController({OutingRepository? repository, bool Function()? switchOn})
      : _repo = repository ?? OutingRepository.instance,
        _switchOn = switchOn ?? _fromMe;

  final OutingRepository _repo;
  final bool Function() _switchOn;

  static bool _fromMe() => SocialMeController.maybe?.itemLimits.peopleSearch ?? false;

  late final PeoplePager<PersonGoing> _pager = PeoplePager<PersonGoing>(fetch: _fetch, idOf: (p) => p.userId, onFailure: _fail);
  final lockedCount = 0.obs;

  /// The paged rows, for the scroll trigger and the footer.
  PagedListController<PersonGoing> get list => _pager.list;
  RxList<PersonGoing> get items => _pager.list.items;
  Rx<PeopleLoad> get state => _pager.state;

  /// Set by the tab: a stale-filter 403 (`peopleSearch`) opens the Plus sheet.
  Future<void> Function(PlusRequiredData data)? onPlusRequired;

  /// Set by the tab: the filters were dropped after a 403, the host should forget them too.
  VoidCallback? onFiltersReset;

  int? _cityKey;
  DateTimeRange? _range;
  PeopleFilters _filters = PeopleFilters.none;
  // The filters page 1 was asked with; its next pages send the same (the cursor belongs to them).
  PeopleFilters _wire = PeopleFilters.none;
  int _head = 0;
  bool? _lastSwitch;
  Worker? _limits;

  int? get cityKey => _cityKey;
  DateTimeRange? get range => _range;
  PeopleFilters get filters => _filters;
  bool get switchOn => _switchOn();

  /// The filters that go on the wire: none while the switch is off.
  PeopleFilters get sentFilters => switchOn ? _filters : PeopleFilters.none;

  bool get isEmpty => state.value == PeopleLoad.ready && items.isEmpty && lockedCount.value == 0;

  @override
  void onInit() {
    super.onInit();
    final me = SocialMeController.maybe;
    _lastSwitch = switchOn;
    if (me != null) _limits = ever(me.me, (_) => limitsChanged());
  }

  @override
  void onClose() {
    _limits?.dispose();
    _pager.dispose();
    super.onClose();
  }

  /// Called when `/social/me` changes; reloads only when the people-search switch flipped (a purchase or a downgrade).
  void limitsChanged() {
    final on = switchOn;
    if (on == _lastSwitch) return;
    _lastSwitch = on;
    if (_cityKey != null) unawaited(reload(force: true));
  }

  /// Applies the query of the host (place, dates, filters); a new query clears the cards of the old one.
  Future<void> show({required int cityKey, DateTimeRange? range, PeopleFilters filters = PeopleFilters.none}) {
    final same = cityKey == _cityKey && range == _range && filters == _filters;
    if (same && state.value != PeopleLoad.idle) return Future.value();
    _cityKey = cityKey;
    _range = range;
    _filters = filters;
    if (!same) lockedCount.value = 0;
    return _load(clear: !same);
  }

  Future<void> retry() => reload(force: true);

  /// Page 1 of the current query; the shown cards stay until it answers.
  Future<void> reload({bool force = false}) => _load(force: force);

  Future<void> _load({bool clear = false, bool force = false}) =>
      _cityKey == null ? Future.value() : _pager.first(clear: clear, force: force);

  Future<KeysetPage<PersonGoing>> _fetch(String? cursor, {bool force = false}) async {
    final first = cursor == null;
    if (first) _wire = sentFilters;
    final head = first ? ++_head : _head;
    final f = _wire;
    final r = await _repo.peopleGoing(
      cityKey: _cityKey!,
      from: _range?.start,
      to: _range?.end,
      sort: f.sortParam,
      active: f.active,
      gender: f.gender,
      ageMin: f.ageMin,
      ageMax: f.ageMax,
      cursor: cursor,
      force: force || !first,
    );
    switch (r) {
      case OutingOk<PeopleGoing>(:final value):
        if (first && head == _head) lockedCount.value = math.max(0, value.lockedCount);
        return KeysetPage<PersonGoing>(items: value.items, nextCursor: value.nextCursor);
      case OutingErr<PeopleGoing>(:final failure):
        throw PeoplePager.errorOf(failure);
    }
  }

  Future<void> _fail(Object error, {required bool next}) async {
    // Stale advanced filters, or a next page asked after the plan ended: page 1 again as the server now allows.
    if (error is OutingPlusRequired && error.data.feature == 'peopleSearch' && (next || !_filters.isEmpty)) {
      final stale = !_filters.isEmpty;
      if (stale) {
        _filters = PeopleFilters.none;
        onFiltersReset?.call();
      }
      SocialMeController.maybe?.invalidate();
      _pager.stop();
      lockedCount.value = 0;
      final gate = onPlusRequired;
      if (stale && gate != null) unawaited(gate(error.data));
      await reload(force: true);
      return;
    }
    if (error is OutingRateLimited) AppToast.error(OutingStrings.waitMoment);
    if (!next && lockedCount.value > 0) state.value = PeopleLoad.ready;
  }
}
