import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../../services/api_service.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/dio_error_mapper.dart';
import '../../../utils/network_retry.dart';
import '../../outings/dates/outing_travel.dart';
import '../../stay/models/stay_nearby_model.dart';
import '../data/trip_repository.dart';
import '../trip_constants.dart';
import '../trip_strings_a2.dart';
import '../utils/trip_clock.dart';
import '../utils/trip_geo.dart';
import '../utils/trip_stay_rank.dart';

/// The stay nights of a plan from today (07 D11): check-in = the later of the arrival day and today (IST), check-out =
/// the leaving day. Empty when the trip has no night left.
class StayWindow {
  const StayWindow({required this.checkIn, required this.checkOut});

  final DateTime checkIn;
  final DateTime checkOut;

  int get nights => TripClock.daysBetween(checkIn, checkOut);

  bool get isEmpty => nights < 1;

  List<DateTime> get nightDates => [for (var i = 0; i < nights; i++) DateTime(checkIn.year, checkIn.month, checkIn.day + i)];

  static StayWindow? of(DateTime? start, DateTime? end, DateTime today) {
    if (start == null || end == null) return null;
    final s = TripClock.dateOnly(start), e = TripClock.dateOnly(end), t = TripClock.dateOnly(today);
    final from = s.isBefore(t) ? t : s;
    return StayWindow(checkIn: from, checkOut: e);
  }

  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// The stay list of one outing: the whole city set from `GET /stays/nearby` (Redis per city), ranked on the phone by
/// the city centre (CASE A) or by the average km to the plan's places (CASE B).
class TripSupplyController extends GetxController {
  static TripSupplyController get to =>
      Get.isRegistered<TripSupplyController>() ? Get.find<TripSupplyController>() : Get.put(TripSupplyController(), permanent: true);

  static const _homestay = 'Homestay';
  static const _hostel = 'Hostel';
  static const pricePresets = [2000, 4000, 8000];

  final stays = <StayNearbyModel>[].obs;
  final stayLoading = false.obs;
  final stayFailed = false.obs;
  final citiesUnavailable = false.obs;
  final stayTabOff = false.obs;
  final byPlaces = false.obs;
  final Map<String, TripStayFit> _stayFits = {};

  final maxPrice = RxnInt();
  final onlyHomestay = false.obs;
  final onlyHostel = false.obs;
  final hostelAvailable = false.obs;
  final asksLeft = RxnInt();

  /// `GET /stays/nearby` (Redis per city on the server); a fake in tests.
  @visibleForTesting
  static Future<Map<String, dynamic>> Function(Map<String, dynamic> params) fetchNearby = _apiNearby;

  static Future<Map<String, dynamic>> _apiNearby(Map<String, dynamic> params) => withRetry(() => ApiService.get('/stays/nearby', params: params));

  int _seq = 0;
  String? _loadedKey;
  OutingTravel? _travel;
  StayWindow? _window;
  TripPoint? _near;

  bool _isTabInactive(Object e) => DioErrorMapper.errorType(e) == ApiService.tabInactiveType;

  bool _isUnauthorized(Object e) => e is DioException && e.response?.statusCode == 401;

  bool _isCitiesUnavailable(Object e) => DioErrorMapper.errorType(e) == TripErrorTypes.citiesUnavailable;

  bool get hasStayFilters => maxPrice.value != null || onlyHomestay.value || onlyHostel.value;

  TripStayFit? stayFitOf(String id) => _stayFits[id];

  int? stayPriceOf(StayNearbyModel s) => TripStayRank.priceOf(_stayFits[s.id], s.minPricePerNight);

  StayWindow? get window => _window;

  List<StayNearbyModel> get filteredStays {
    final max = maxPrice.value;
    final homestay = onlyHomestay.value;
    final hostel = onlyHostel.value && hostelAvailable.value;
    if (max == null && !homestay && !hostel) return stays.toList();
    return stays.where((s) {
      if (max != null) {
        final price = stayPriceOf(s);
        if (price == null || price > max) return false;
      }
      if (homestay || hostel) {
        final type = s.stayTypeName;
        final match = (homestay && type == _homestay) || (hostel && type == _hostel);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  void clearStayFilters() {
    maxPrice.value = null;
    onlyHomestay.value = false;
    onlyHostel.value = false;
  }

  /// Query of `/stays/nearby` for the party: guests = adults + children, nights and check-in of the window.
  static Map<String, dynamic> partyParams({required int guests, required StayWindow? window}) => {
        'guests': guests.clamp(1, TripConstants.stayGuestsMax).toInt(),
        if (window != null && !window.isEmpty) 'nights': window.nights,
        if (window != null && !window.isEmpty) 'checkIn': StayWindow.iso(window.checkIn),
      };

  /// Points the list is ranked by; [near] (a problem sheet point) wins over places and centre.
  static TripStayAnchor anchorOf(OutingTravel t, {TripPoint? near}) {
    if (near != null) return TripStayAnchor([near]);
    final places = [
      for (final p in t.placeItems)
        if (p.latitude != null && p.longitude != null) (lat: p.latitude!, lng: p.longitude!),
    ];
    if (places.isNotEmpty) return TripStayAnchor(places);
    final c = t.point;
    return TripStayAnchor([if (c != null) (lat: c.latitude, lng: c.longitude)]);
  }

  void setNear(double? lat, double? lng) {
    final point = lat == null || lng == null ? null : (lat: lat, lng: lng);
    _near = point != null && TripGeo.valid(point) ? point : null;
  }

  String _keyOf(OutingTravel t, StayWindow? w) =>
      '${t.tripId}|${t.city.key}|${w == null ? '' : StayWindow.iso(w.checkIn)}|${w?.nights ?? 0}|${t.people}|${t.places.version}|${t.placeItems.length}|${_near?.lat},${_near?.lng}';

  /// Loads once per (outing, window, party, places); the same key keeps the list.
  Future<void> ensureStays(OutingTravel t, {StayWindow? window}) async {
    _travel = t;
    _window = window ?? StayWindow.of(t.start, t.end, TripClock.today());
    if (_loadedKey != _keyOf(t, _window)) await loadStays();
  }

  Future<void> loadStays() async {
    final t = _travel;
    final c = t?.point;
    if (t == null || c == null || stayTabOff.value) {
      _seq++;
      _loadedKey = null;
      _stayFits.clear();
      stays.clear();
      stayFailed.value = false;
      stayLoading.value = false;
      return;
    }
    final seq = ++_seq;
    final key = _keyOf(t, _window);
    _loadedKey = key;
    stays.clear();
    _stayFits.clear();
    hostelAvailable.value = false;
    stayFailed.value = false;
    stayLoading.value = true;
    final anchor = anchorOf(t, near: _near);
    byPlaces.value = _near == null && t.hasPlaces;
    try {
      final res = await fetchNearby({
        'latitude': c.latitude,
        'longitude': c.longitude,
        'cityKey': t.city.key,
        ...partyParams(guests: t.people, window: _window),
      });
      if (seq != _seq) return;
      final data = res['data'];
      final rows = (data is Map<String, dynamic> ? (data['items'] as List?) ?? const [] : const []).whereType<Map<String, dynamic>>();
      final byId = <String, StayNearbyModel>{};
      final good = <Map<String, dynamic>>[];
      for (final r in rows) {
        try {
          final m = StayNearbyModel.fromJson(r);
          byId.putIfAbsent(m.id, () => m);
          good.add(r);
        } catch (_) {}
      }
      final ranked = await TripStayRank.rankAsync(good, anchor);
      if (seq != _seq) return;
      _stayFits
        ..clear()
        ..addEntries(ranked.map((f) => MapEntry(f.id, f)));
      final items = [for (final f in ranked) ?byId[f.id]];
      stays.assignAll(items);
      hostelAvailable.value = items.any((s) => s.stayTypeName == _hostel);
      citiesUnavailable.value = false;
    } catch (e) {
      if (seq != _seq) return;
      _loadedKey = null;
      if (_isCitiesUnavailable(e)) citiesUnavailable.value = true;
      if (_isTabInactive(e)) {
        stayTabOff.value = true;
        stays.clear();
        AppToast.warning(TripStringsA2.staysOff);
      } else if (!_isUnauthorized(e)) {
        stayFailed.value = true;
      }
    } finally {
      if (seq == _seq) stayLoading.value = false;
    }
  }
}
