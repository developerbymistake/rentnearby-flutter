import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/dio_error_mapper.dart';
import '../data/trip_repository.dart';
import '../models/trip_spot_model.dart';
import '../trip_constants.dart';
import '../trip_strings_mca_a2.dart';
import '../utils/trip_spot_picks.dart';
import '../utils/trip_spots_cache.dart';

class TripSpotsController extends GetxController {
  final int cityKey;
  final Set<String> existingIds;
  final int otherSpots;

  TripSpotsController(this.cityKey, {this.existingIds = const {}, this.otherSpots = 0});

  final _repo = const TripRepository();

  final items = <TripSpotModel>[].obs;
  final isLoading = false.obs;
  final isLoadingMore = false.obs;
  final loadFailed = false.obs;
  final plannerOff = false.obs;
  final loadError = ''.obs;
  final status = TripSpotStatus.ready.obs;
  final hasMore = false.obs;
  final total = 0.obs;
  final cityName = ''.obs;
  final selected = <String>{}.obs;
  final filter = Rxn<String>();
  final limit = (-1).obs;
  final offline = false.obs;
  // A failed next page is only asked again by [retryMore] or a reload.
  final moreFailed = false.obs;
  List<String> _allCategories = const [];
  String? nextCursor;
  String version = '';
  int _seq = 0;
  bool _loadingAll = false;
  bool _moreInFlight = false;
  bool _restarted = false;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  List<TripSpotModel> get mustSee => TripSpotPicks.mustSee(items);

  bool get isNotReady => status.value == TripSpotStatus.notReady;

  List<String> get categories {
    if (_allCategories.isNotEmpty) return _allCategories;
    final seen = <String>{};
    return [for (final s in items) if (seen.add(s.category)) s.category];
  }

  List<TripSpotModel> get visible {
    final f = filter.value;
    return TripSpotModel.photoFirst(f == null ? items.toList() : items.where((s) => s.category == f).toList());
  }

  bool get atLimit => limit.value >= 0 && selected.length >= limit.value;

  List<TripSpotModel> get chosen => items.where((s) => selected.contains(s.id)).toList();

  Future<void> load() async {
    final seq = ++_seq;
    isLoading.value = true;
    loadFailed.value = false;
    loadError.value = '';
    plannerOff.value = false;
    moreFailed.value = false;
    try {
      final page = await _repo.spots(cityKey);
      if (seq != _seq) return;
      version = page.version;
      _allCategories = page.categories;
      items.assignAll(page.items);
      offline.value = false;
      _saveCache(page);
      status.value = page.status;
      cityName.value = page.cityName;
      total.value = page.total;
      hasMore.value = page.hasMore;
      nextCursor = page.nextCursor;
    } catch (e) {
      if (seq != _seq) return;
      final type = DioErrorMapper.errorType(e);
      if (type == TripErrorTypes.plannerDisabled) {
        plannerOff.value = true;
      } else if (type == TripErrorTypes.cityNotFound) {
        status.value = TripSpotStatus.notReady;
      } else if (items.isEmpty && _useCache()) {
        offline.value = true;
      } else if (!(e is DioException && e.response?.statusCode == 401)) {
        loadFailed.value = true;
        loadError.value = DioErrorMapper.isNetworkError(e) ? '' : DioErrorMapper.toMessage(e, '');
      }
    } finally {
      if (seq == _seq) isLoading.value = false;
    }
  }

  void _saveCache(TripSpotsPage page) {
    if (page.isNotReady || page.items.isEmpty) return;
    try {
      TripSpotsCache.save(cityKey, items.toList(), version);
    } catch (_) {}
  }

  void _saveMore(TripSpotsPage page) {
    if (page.isNotReady || page.items.isEmpty) return;
    try {
      if (page.version == version) TripSpotsCache.save(cityKey, items.toList(), version);
    } catch (_) {}
  }

  bool _useCache() {
    List<TripSpotModel>? cached;
    String? cachedVersion;
    try {
      cached = TripSpotsCache.load(cityKey);
      cachedVersion = TripSpotsCache.versionOf(cityKey);
    } catch (_) {
      return false;
    }
    if (cached == null || cached.isEmpty) return false;
    version = cachedVersion ?? '';
    _allCategories = const [];
    items.assignAll(cached);
    status.value = TripSpotStatus.ready;
    total.value = cached.length;
    hasMore.value = false;
    nextCursor = null;
    return true;
  }

  Future<bool> loadMore() async {
    if (!hasMore.value || isLoading.value || _moreInFlight) return false;
    final seq = _seq;
    _moreInFlight = true;
    isLoadingMore.value = true;
    moreFailed.value = false;
    try {
      final page = await _repo.spots(cityKey, cursor: nextCursor);
      if (seq != _seq) return false;
      // The list moved to a new version between pages: start again from page 1 once, so one version is shown and stored.
      if (!page.isNotReady && page.version != version && !_restarted) {
        _restarted = true;
        await load();
        return !loadFailed.value && !offline.value;
      }
      final known = items.map((s) => s.id).toSet();
      items.addAll(page.items.where((s) => known.add(s.id)));
      _saveMore(page);
      status.value = page.status;
      total.value = page.total;
      hasMore.value = page.hasMore;
      nextCursor = page.nextCursor;
      return true;
    } catch (_) {
      if (seq == _seq) moreFailed.value = true;
      return false;
    } finally {
      _moreInFlight = false;
      if (!_loadingAll) isLoadingMore.value = false;
    }
  }

  Future<void> loadAll() async {
    if (_loadingAll) return;
    _loadingAll = true;
    isLoadingMore.value = true;
    try {
      while (hasMore.value) {
        if (_moreInFlight) {
          await Future.delayed(const Duration(milliseconds: 100));
          continue;
        }
        if (!await loadMore()) break;
      }
    } finally {
      _loadingAll = false;
      isLoadingMore.value = false;
    }
  }

  // Picks restored from a saved draft may sit on a page that is not loaded yet.
  Future<void> ensureSelectedLoaded() async {
    while (isLoading.value) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    while (hasMore.value && selected.any((id) => !items.any((s) => s.id == id))) {
      if (_moreInFlight) {
        await Future.delayed(const Duration(milliseconds: 100));
        continue;
      }
      if (!await loadMore()) break;
    }
  }

  // With a category picked the rest of the city loads, so the retry continues all of it.
  Future<void> retryMore() {
    moreFailed.value = false;
    return filter.value == null ? loadMore() : loadAll();
  }

  void setFilter(String? c) {
    filter.value = c;
    if (c != null && hasMore.value) loadAll();
  }

  bool toggle(String id) {
    if (selected.contains(id)) {
      selected.remove(id);
      return true;
    }
    if (atLimit) return false;
    if (selected.length + existingIds.length + otherSpots >= TripConstants.maxSpots) {
      AppToast.warning(TripStringsMcaA2.maxPlaces);
      return false;
    }
    selected.add(id);
    return true;
  }
}
