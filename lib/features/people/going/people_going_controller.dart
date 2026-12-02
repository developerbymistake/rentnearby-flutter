import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../utils/app_toast.dart';
import '../../explore/models/explore_models.dart';
import '../../outings/data/outing_errors.dart';
import '../../outings/data/outing_repository.dart';
import '../../outings/outing_strings.dart';
import '../../plan_limits/item_limit_models.dart';
import '../../social/shared/social_me_controller.dart';
import 'people_filters.dart';

enum PeopleLoad { idle, loading, ready, failed, offline }

/// S9 people going to a city (`GET /trips/people`): one bounded page; free = open cards + a locked count.
/// Advanced filters are sent only while `itemLimits.peopleSearch` is on; a change of that switch reloads.
class PeopleGoingController extends GetxController {
  PeopleGoingController({OutingRepository? repository, bool Function()? switchOn})
      : _repo = repository ?? OutingRepository.instance,
        _switchOn = switchOn ?? _fromMe;

  final OutingRepository _repo;
  final bool Function() _switchOn;

  static bool _fromMe() => SocialMeController.maybe?.itemLimits.peopleSearch ?? false;

  final items = <PersonGoing>[].obs;
  final lockedCount = 0.obs;
  final state = PeopleLoad.idle.obs;

  /// Set by the tab: a stale-filter 403 (`peopleSearch`) opens the Plus sheet.
  Future<void> Function(PlusRequiredData data)? onPlusRequired;

  /// Set by the tab: the filters were dropped after a 403, the host should forget them too.
  VoidCallback? onFiltersReset;

  int? _cityKey;
  DateTimeRange? _range;
  PeopleFilters _filters = PeopleFilters.none;
  int _seq = 0;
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
    if (!same) {
      items.clear();
      lockedCount.value = 0;
    }
    return reload();
  }

  Future<void> retry() => reload(force: true);

  Future<void> reload({bool force = false}) async {
    final key = _cityKey;
    if (key == null) return;
    final seq = ++_seq;
    final f = sentFilters;
    state.value = PeopleLoad.loading;
    final r = await _repo.peopleGoing(
      cityKey: key,
      from: _range?.start,
      to: _range?.end,
      sort: f.sortParam,
      active: f.active,
      gender: f.gender,
      ageMin: f.ageMin,
      ageMax: f.ageMax,
      force: force,
    );
    if (seq != _seq || isClosed) return;
    switch (r) {
      case OutingOk<PeopleGoing>(:final value):
        items.assignAll(value.items);
        lockedCount.value = value.lockedCount < 0 ? 0 : value.lockedCount;
        state.value = PeopleLoad.ready;
      case OutingErr<PeopleGoing>(:final failure):
        await _fail(failure);
    }
  }

  Future<void> _fail(OutingFailure failure) async {
    if (failure is OutingPlusRequired && failure.data.feature == 'peopleSearch' && !_filters.isEmpty) {
      _filters = PeopleFilters.none;
      onFiltersReset?.call();
      SocialMeController.maybe?.invalidate();
      state.value = PeopleLoad.idle;
      final gate = onPlusRequired;
      if (gate != null) unawaited(gate(failure.data));
      await reload(force: true);
      return;
    }
    if (failure is OutingRateLimited) AppToast.error(OutingStrings.waitMoment);
    if (items.isNotEmpty || lockedCount.value > 0) {
      state.value = PeopleLoad.ready;
      return;
    }
    state.value = failure is OutingOffline ? PeopleLoad.offline : PeopleLoad.failed;
  }
}
