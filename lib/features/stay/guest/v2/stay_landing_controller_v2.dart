import 'dart:async';
import 'package:get/get.dart';
import 'package:maplibre_gl/maplibre_gl.dart' show LatLng;
import '../../../../config/app_tabs.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../nearby/controllers/nearby_centre_controller.dart';
import '../../../nearby/controllers/nearby_feed_controller.dart';
import '../../../nearby/models/nearby_models.dart';
import '../../../trip/travel_find.dart';
import 'stay_feed_item.dart';
import 'stay_feed_repository.dart';

class StayLandingControllerV2 extends NearbyFeedController<StayFeedItem> {
  static const tag = 'stays-v2';
  static const defaultSort = 'nearest';

  StayLandingControllerV2({this.root = true, TravelCity? city, StayFeedRepository? repo})
      : fixedCity = Rxn<TravelCity>(city),
        _repo = repo ?? StayFeedRepository();

  final bool root;

  /// A trip city this list was opened for; it stays on this screen only and never moves the app's search centre.
  final Rxn<TravelCity> fixedCity;

  final selectedStayTypeId = Rxn<String>();
  final selectedMeals = Rxn<String>();
  final sortBy = defaultSort.obs;
  final resetGeneration = 0.obs;
  final stayPostedTrigger = 0.obs;
  final StayFeedRepository _repo;
  final _workers = <Worker>[];

  @override
  int? get tabIndex => root ? AppTabs.stays : null;

  @override
  String idOf(StayFeedItem item) => item.id;

  @override
  Future<NearbyPage<StayFeedItem>> fetchPage(String? token) {
    final city = fixedCity.value;
    return _repo.fetch(
      centre: city == null ? NearbyCentreController.to.centre : LatLng(city.lat, city.lng),
      stayTypeId: selectedStayTypeId.value,
      meals: selectedMeals.value,
      token: token,
    );
  }

  void dropFixedCity() {
    if (fixedCity.value == null) return;
    fixedCity.value = null;
    unawaited(reload());
  }

  @override
  void onInit() {
    super.onInit();
    _workers.add(ever(stayPostedTrigger, (_) => markDirty()));
    final rx = root ? tabRx : null;
    if (rx != null) {
      var previous = rx.value;
      _workers.add(ever<int>(rx, (i) {
        if (previous == AppTabs.stays && i != AppTabs.stays) resetFilters();
        previous = i;
      }));
    }
  }

  void resetFilters() {
    final changed = selectedStayTypeId.value != null || selectedMeals.value != null || sortBy.value != defaultSort;
    if (!changed) return;
    selectedStayTypeId.value = null;
    selectedMeals.value = null;
    sortBy.value = defaultSort;
    resetGeneration.value++;
    markDirty();
  }

  @override
  void onClose() {
    for (final w in _workers) {
      w.dispose();
    }
    super.onClose();
  }

  void setStayType(String? id) {
    if (selectedStayTypeId.value == id) return;
    selectedStayTypeId.value = id;
    unawaited(reload());
  }

  void applyFilters({String? meals, String? stayTypeId, required String sort}) {
    final changed = selectedMeals.value != meals || selectedStayTypeId.value != stayTypeId;
    selectedMeals.value = meals;
    selectedStayTypeId.value = stayTypeId;
    sortBy.value = sort;
    if (changed) unawaited(reload());
  }

  List<StayFeedItem> sorted(List<StayFeedItem> list) {
    final s = sortBy.value;
    if (s == defaultSort) return list;
    final out = [...list];
    num price(StayFeedItem x) => x.minPrice ?? double.infinity;
    out.sort((a, b) => s == 'price_asc' ? price(a).compareTo(price(b)) : (b.minPrice ?? -1).compareTo(a.minPrice ?? -1));
    return out;
  }

  void refreshOwnerStatus() {
    final auth = Get.find<AuthController>();
    if (auth.staysEnabled) unawaited(auth.refreshProfile());
  }
}
