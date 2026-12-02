import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../services/api_service.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/dio_error_mapper.dart';
import '../../../utils/network_retry.dart';
import '../../owner_core/json/owner_json.dart';
import '../../stay_owner/enquiries_tab/stay_work_format.dart';
import '../../stay_owner/home/stay_owner_home_controller.dart';
import '../../trip/data/trip_enquiry_repository.dart';
import '../../trip/models/trip_enquiry_model.dart';
import '../../trip/models/trip_offer_model.dart';
import '../../trip/trip_strings.dart';
import '../models/stay_owner_model.dart';
import '../setup/stay_repository.dart';
import 'stay_enquiry_owner_view.dart';

class StayEnquiryBucket {
  static const String newOnes = 'new';
  static const String offered = 'offered';
  static const String confirmed = 'confirmed';
  static const String closed = 'closed';
  static const List<String> all = [newOnes, offered, confirmed, closed];

  static bool hasEnded(TripEnquiryModel e) {
    final out = e.checkOut;
    if (out == null) return false;
    final now = StayWorkFormat.now();
    return DateTime(out.year, out.month, out.day).isBefore(DateTime(now.year, now.month, now.day));
  }

  static String of(TripEnquiryModel e) {
    final bucket = switch (e.status) {
      TripEnquiryStatuses.asked || TripEnquiryStatuses.countered => newOnes,
      TripEnquiryStatuses.offered => offered,
      TripEnquiryStatuses.confirmedByTraveller || TripEnquiryStatuses.confirmedByBoth => confirmed,
      _ => closed,
    };
    if (bucket == confirmed && hasEnded(e)) return closed;
    return bucket;
  }
}

class StayEnquiriesController extends GetxController {
  static StayEnquiriesController ensure() =>
      Get.isRegistered<StayEnquiriesController>() ? Get.find<StayEnquiriesController>() : Get.put(StayEnquiriesController());

  static const int pageSize = 20;
  static const String _offerLimit = 'OfferLimit';
  static const String changeTouchesBlock = 'ChangeTouchesBlock';

  final _repo = const TripEnquiryRepository();
  final bucket = StayEnquiryBucket.newOnes.obs;
  final focusId = RxnString();
  final items = <TripEnquiryModel>[].obs;
  final counts = const TripOwnerCounts().obs;
  final newCount = 0.obs;
  final loading = false.obs;
  final loadingMore = false.obs;
  final loadMoreFailed = false.obs;
  final hasMore = false.obs;
  final failed = false.obs;
  final executionDisabled = false.obs;
  final busyIds = <String>{}.obs;
  final stay = Rxn<StayOwnerModel>();
  final views = <String, StayEnquiryOwnerView>{}.obs;
  final stale = false.obs;
  final changeRequests = 0.obs;

  static Future<Map<String, dynamic>> Function(String status, int page, int pageSize)? debugFetch;

  StayEnquiryOwnerView viewOf(String id) => views[id] ?? StayEnquiryOwnerView.empty;

  Future<({TripOwnerEnquiryPage page, Map<String, StayEnquiryOwnerView> views})> _ownerPage(String status, int page) async {
    final fetch = debugFetch;
    final res = fetch != null
        ? await fetch(status, page, pageSize)
        : await withRetry(() => ApiService.get('/trips/enquiries/owner', params: {'status': status, 'page': page, 'pageSize': pageSize}));
    final data = OwnerJson.map(res['data']);
    final parsed = <String, StayEnquiryOwnerView>{};
    for (final raw in OwnerJson.list(data['items'], (m) => m)) {
      final id = OwnerJson.str(raw['id']);
      if (id.isNotEmpty) parsed[id] = StayEnquiryOwnerView.fromJson(raw);
    }
    changeRequests.value = OwnerJson.integer(OwnerJson.map(data['counts'])['changeRequests'], changeRequests.value);
    return (page: TripOwnerEnquiryPage.fromJson(data), views: parsed);
  }

  static const Duration staleAfter = Duration(seconds: 30);
  DateTime? _loadedAt;

  bool get stale30s {
    final at = _loadedAt;
    return at == null || DateTime.now().difference(at) >= staleAfter;
  }

  int _page = 1;
  int _requestId = 0;
  String? lastErrorType;
  String? lastErrorMessage;
  int? lastStatus;

  void reset() {
    _requestId++;
    items.clear();
    counts.value = const TripOwnerCounts();
    newCount.value = 0;
    bucket.value = StayEnquiryBucket.newOnes;
    hasMore.value = false;
    failed.value = false;
    executionDisabled.value = false;
    loading.value = false;
    loadingMore.value = false;
    busyIds.clear();
    stay.value = null;
    views.clear();
    stale.value = false;
    changeRequests.value = 0;
    _page = 1;
  }

  Future<void> loadBadge() async {
    try {
      final r = await _ownerPage(StayEnquiryBucket.newOnes, 1);
      if (isClosed) return;
      _setCounts(r.page.counts);
    } catch (_) {}
  }

  Future<void> selectBucket(String value) async {
    if (bucket.value == value && !failed.value) return;
    bucket.value = value;
    await load();
  }

  Future<void> load() async {
    final id = ++_requestId;
    final status = bucket.value;
    _page = 1;
    loading.value = true;
    failed.value = false;
    executionDisabled.value = false;
    loadMoreFailed.value = false;
    stale.value = false;
    items.clear();
    hasMore.value = false;
    try {
      final r = await _ownerPage(status, 1);
      if (id != _requestId || isClosed) return;
      final page = r.page;
      views.assignAll(r.views);
      items.assignAll(page.items);
      hasMore.value = page.hasMore;
      _loadedAt = DateTime.now();
      _setCounts(page.counts);
    } catch (e) {
      if (id != _requestId) return;
      failed.value = true;
      executionDisabled.value = DioErrorMapper.errorType(e) == TripEnquiryErrorTypes.executionDisabled;
    } finally {
      if (id == _requestId) loading.value = false;
    }
  }

  Future<void> refreshList() async {
    final id = ++_requestId;
    final status = bucket.value;
    try {
      final r = await _ownerPage(status, 1);
      if (id != _requestId || isClosed) return;
      final page = r.page;
      _page = 1;
      stale.value = false;
      views.assignAll(r.views);
      _loadedAt = DateTime.now();
      items.assignAll(page.items);
      hasMore.value = page.hasMore;
      failed.value = false;
      executionDisabled.value = false;
      loadMoreFailed.value = false;
      _setCounts(page.counts);
    } catch (e) {
      if (id != _requestId || isClosed) return;
      if (items.isNotEmpty) stale.value = true;
      if (items.isEmpty) {
        failed.value = true;
        executionDisabled.value = DioErrorMapper.errorType(e) == TripEnquiryErrorTypes.executionDisabled;
      }
    }
  }

  Future<void> loadMore() async {
    if (loading.value || loadingMore.value || !hasMore.value) return;
    final id = _requestId;
    final status = bucket.value;
    loadingMore.value = true;
    loadMoreFailed.value = false;
    try {
      final r = await _ownerPage(status, _page + 1);
      if (id != _requestId || isClosed) return;
      final page = r.page;
      views.addAll(r.views);
      _page++;
      final known = items.map((e) => e.id).toSet();
      items.addAll(page.items.where((e) => !known.contains(e.id)));
      hasMore.value = page.hasMore;
      _setCounts(page.counts);
    } catch (_) {
      if (id == _requestId) loadMoreFailed.value = true;
    } finally {
      if (id == _requestId) loadingMore.value = false;
    }
  }

  Future<String?> bucketFor(String enquiryId) async {
    try {
      return StayEnquiryBucket.of(await _repo.get(enquiryId));
    } catch (_) {
      return null;
    }
  }

  Future<void> refreshOne(String enquiryId) async {
    try {
      _upsert(await _repo.get(enquiryId));
    } catch (_) {}
  }

  Future<StayOwnerModel?> ensureStay() async {
    try {
      stay.value = await const StayRepository().getMine();
    } catch (_) {}
    return stay.value;
  }

  Future<bool> sendOffer(TripEnquiryModel e, Map<String, dynamic> body) async {
    final result = await _act<({TripEnquiryModel enquiry, TripOfferModel offer})>(
      e.id,
      () => _repo.sendOffer(e.id, body),
      TripStrings.couldNotLoad,
      (r) => r.enquiry,
      inline: true,
    );
    if (result != null) AppToast.success(TripStrings.offerSent);
    return result != null;
  }

  Future<bool> revisedOffer(TripEnquiryModel e, Map<String, dynamic> body) async {
    final result = await _act<({TripEnquiryModel enquiry, TripOfferModel offer})>(
      e.id,
      () => _repo.revisedOffer(e.id, body),
      TripStrings.couldNotLoad,
      (r) => r.enquiry,
      limitMessage: TripStrings.revisedLimit,
      inline: true,
    );
    if (result != null) AppToast.success(TripStrings.revisedSent);
    return result != null;
  }

  Future<bool> acceptChange(String id, String offerId) async {
    final result = await _act<TripEnquiryModel>(id, () => _repo.acceptChange(id, offerId), TripStrings.couldNotLoad, (r) => r, inline: true);
    if (result != null) {
      AppToast.success(TripStrings.changeAccepted);
    } else if (lastErrorType != changeTouchesBlock && lastErrorMessage != null && const {400, 409, 422}.contains(lastStatus)) {
      AppToast.error(lastErrorMessage!);
      refreshOne(id);
    }
    return result != null;
  }

  Future<bool> notAvailable(String enquiryId) async =>
      await _act<TripEnquiryModel>(enquiryId, () => _repo.notAvailable(enquiryId), TripStrings.couldNotLoad, (r) => r) != null;

  Future<void> afterExternalChange(String enquiryId) async {
    await refreshOne(enquiryId);
    await loadBadge();
  }

  Future<T?> _act<T>(
    String id,
    Future<T> Function() call,
    String fallback,
    TripEnquiryModel Function(T) pick, {
    bool inline = false,
    String? limitMessage,
  }) async {
    if (busyIds.contains(id)) return null;
    lastErrorType = null;
    lastErrorMessage = null;
    lastStatus = null;
    busyIds.add(id);
    try {
      final result = await call();
      _upsert(pick(result));
      loadBadge();
      return result;
    } catch (e) {
      lastErrorType = DioErrorMapper.errorType(e);
      lastErrorMessage = DioErrorMapper.serverMessage(e);
      final status = e is DioException ? e.response?.statusCode : null;
      lastStatus = status;
      final showInline = inline && lastErrorMessage != null && (status == 400 || status == 409 || status == 422);
      if (limitMessage != null && lastErrorType == _offerLimit) {
        AppToast.warning(limitMessage);
      } else if (!showInline) {
        _toastError(e, fallback);
      }
      if (lastErrorType == TripEnquiryErrorTypes.concurrent || lastErrorType == TripEnquiryErrorTypes.enquiryClosed) refreshOne(id);
      return null;
    } finally {
      busyIds.remove(id);
    }
  }

  void _toastError(Object e, String fallback) {
    final type = DioErrorMapper.errorType(e);
    if (type == TripEnquiryErrorTypes.concurrent) {
      AppToast.warning(TripStrings.justChanged);
    } else if (DioErrorMapper.isNetworkError(e)) {
      AppToast.error(TripStrings.noNetwork);
    } else {
      AppToast.error(DioErrorMapper.toMessage(e, fallback, showRawMessageForStatusCodes: {400, 403, 409, 422, 429}));
    }
  }

  void _upsert(TripEnquiryModel updated) {
    final i = items.indexWhere((e) => e.id == updated.id);
    if (i < 0) return;
    if (StayEnquiryBucket.of(updated) == bucket.value) {
      items[i] = updated;
    } else {
      items.removeAt(i);
    }
  }

  void _setCounts(TripOwnerCounts c) {
    counts.value = c;
    newCount.value = c.newCount;
    StayOwnerHomeController.maybe?.centreBadge.value = c.newCount + changeRequests.value;
  }

  Future<bool> acceptChangeConfirmed(String id, String offerId) async {
    final result = await _act<TripEnquiryModel>(
      id,
      () async => TripEnquiryModel.fromJson(OwnerJson.map((await ApiService.post('/trips/enquiries/$id/change-request/$offerId/accept?confirm=true', const {}))['data'])),
      TripStrings.couldNotLoad,
      (r) => r,
    );
    if (result != null) AppToast.success(TripStrings.changeAccepted);
    return result != null;
  }

  Future<bool> cancelBooking(String id, String reason) async {
    final result = await _act<TripEnquiryModel>(
      id,
      () async => TripEnquiryModel.fromJson(OwnerJson.map((await ApiService.post('/trips/enquiries/$id/cancel', {'reason': reason}))['data'])),
      TripStrings.couldNotLoad,
      (r) => r,
      inline: true,
    );
    return result != null;
  }
}
