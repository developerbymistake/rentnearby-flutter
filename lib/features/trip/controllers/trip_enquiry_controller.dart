import 'dart:async';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/dio_error_mapper.dart';
import '../data/trip_enquiry_repository.dart';
import '../data/trip_shortlist_repository.dart';
import '../enquiries/my_enquiries_controller.dart';
import '../enquiries/my_enquiry_count_controller.dart';
import '../models/trip_enquiry_model.dart';
import '../models/trip_shortlist_model.dart';
import '../trip_strings.dart';
import '../trip_strings_enquiry_simple.dart';
import '../trip_strings_v2_find.dart';
import '../../../services/notification_service.dart';

class TripEnquiryController extends GetxController {
  static TripEnquiryController get to =>
      Get.isRegistered<TripEnquiryController>()
          ? Get.find<TripEnquiryController>()
          : Get.put(TripEnquiryController(), permanent: true);

  TripEnquiryController({TripEnquiryRepository repo = const TripEnquiryRepository()}) : _repo = repo;

  final TripEnquiryRepository _repo;

  final busyIds = <String>{}.obs;

  TripNightConflict? lastConflict;

  String? lastErrorType;

  String? lastErrorMessage;

  int? lastRetryAfterMinutes;

  int? lastAsksLeft;

  TripStepFull? lastStepFull;

  bool get lastWasAskLimit => lastErrorType == TripEnquiryErrorTypes.enquiryLimit;

  String? errorTypeOf(Object e) => DioErrorMapper.errorType(e);

  TripNightConflict? conflictOf(Object e) {
    if (e is! DioException) return null;
    final type = DioErrorMapper.errorType(e);
    if (type != TripEnquiryErrorTypes.nightAlreadyConfirmed && type != TripEnquiryErrorTypes.dayAlreadyBooked) return null;
    final body = e.response?.data;
    final data = body is Map<String, dynamic> ? body['data'] : null;
    if (data is! Map<String, dynamic>) return null;
    final id = data['enquiryId'] as String?;
    if (id == null) return null;
    return TripNightConflict(enquiryId: id, listingName: data['listingName'] as String? ?? '');
  }

  /// Every enquiry row seen in this session, by id (sent here, loaded for a trip, refreshed); screens read it per trip.
  final rows = <String, TripEnquiryModel>{}.obs;
  final loadingTrips = <String>{}.obs;
  final failedTrips = <String>{}.obs;

  void _applyToPlan(Iterable<TripEnquiryModel> items) {
    final next = {for (final e in items) if (e.id.isNotEmpty) e.id: e};
    if (next.isNotEmpty) rows.addAll(next);
  }

  /// The stay rows of one outing, newest first.
  List<TripEnquiryModel> stayRowsOf(String tripId) {
    final out = [for (final e in rows.values) if (e.tripId == tripId && !e.isTaxi) e];
    out.sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));
    return out;
  }

  static const List<String> _tripBuckets = ['waiting', 'offers', 'booked'];

  /// Open, offered and booked stay asks of one outing (first page of each My Enquiries bucket; owners have few).
  Future<void> loadTripRows(String tripId) async {
    if (loadingTrips.contains(tripId)) return;
    loadingTrips.add(tripId);
    failedTrips.remove(tripId);
    try {
      final pages = await Future.wait([for (final b in _tripBuckets) _repo.mine(bucket: b, counts: false, pageSize: 50)]);
      final found = [for (final p in pages) ...p.items.where((e) => e.tripId == tripId)];
      rows.removeWhere((_, e) => e.tripId == tripId && !e.isTaxi && !found.any((f) => f.id == e.id) && e.isOpen);
      _applyToPlan(found);
    } catch (_) {
      failedTrips.add(tripId);
    } finally {
      loadingTrips.remove(tripId);
    }
  }

  void _fail(Object e, {String? enquiryId, String fallback = TripStrings.couldNotLoad, Set<String> silent = const {}}) {
    if (conflictOf(e) != null) return;
    final type = DioErrorMapper.errorType(e);
    if (type != null && silent.contains(type)) return;
    if (type == TripEnquiryErrorTypes.stepFull) return;
    if (type == TripEnquiryErrorTypes.concurrent) {
      AppToast.warning(TripStrings.justChanged);
      if (enquiryId != null) refreshOne(enquiryId);
      return;
    }
    if (DioErrorMapper.isNetworkError(e)) {
      AppToast.error(TripStrings.noNetwork);
      return;
    }
    if (enquiryId != null &&
        (type == TripEnquiryErrorTypes.offerExpired ||
            type == TripEnquiryErrorTypes.offerNotPending ||
            type == TripEnquiryErrorTypes.enquiryClosed)) {
      unawaited(refreshOne(enquiryId));
    }
    if (type == TripEnquiryErrorTypes.dayInPast) {
      AppToast.warning(TripStringsV2Find.pastNight);
      return;
    }
    if (type == TripEnquiryErrorTypes.enquiryLimit) {
      AppToast.warning('${TripStrings.askLimitTitle}. ${TripStrings.askLimitBody(lastRetryAfterMinutes ?? 1)}');
      return;
    }
    if (type == TripEnquiryErrorTypes.executionDisabled) {
      AppToast.warning(DioErrorMapper.serverMessage(e) ?? fallback);
      return;
    }
    AppToast.error(DioErrorMapper.toMessage(e, fallback, showRawMessageForStatusCodes: {400, 403, 409, 422, 429}));
  }

  Future<T?> _guard<T>(String? id, Future<T> Function() run,
      {String fallback = TripStrings.couldNotLoad, Set<String> silent = const {}}) async {
    if (id != null) busyIds.add(id);
    lastConflict = null;
    lastErrorType = null;
    lastErrorMessage = null;
    lastRetryAfterMinutes = null;
    lastStepFull = null;
    try {
      return await run();
    } catch (e) {
      _readLimits(e);
      lastStepFull = TripStepFull.of(e);
      lastConflict = conflictOf(e);
      final network = DioErrorMapper.isNetworkError(e);
      lastErrorType = network ? null : DioErrorMapper.errorType(e);
      lastErrorMessage = network
          ? TripStrings.noNetwork
          : DioErrorMapper.toMessage(e, fallback, showRawMessageForStatusCodes: {400, 403, 409, 422, 429});
      _fail(e, enquiryId: id, fallback: fallback, silent: silent);
      return null;
    } finally {
      if (id != null) busyIds.remove(id);
    }
  }

  void _readLimits(Object e) {
    if (e is! DioException) return;
    final res = e.response;
    lastAsksLeft = TripEnquiryRepository.asksLeftOf(res) ?? lastAsksLeft;
    if (res?.statusCode != 429) return;
    final seconds = int.tryParse(res?.headers.value('retry-after') ?? '');
    lastRetryAfterMinutes = seconds == null || seconds <= 0 ? 1 : (seconds / 60).ceil();
  }

  void _readBatch(TripEnquiryBatch? batch) {
    if (batch != null) lastAsksLeft = batch.asksLeft ?? lastAsksLeft;
  }

  /// Stay ask by dates (07 3.6); one row per stay and the date range.
  Future<TripEnquiryBatch?> sendEnquiry(
    String tripId, {
    required DateTime checkIn,
    required DateTime checkOut,
    required List<String> stayIds,
    String? clientRequestId,
  }) async {
    final batch = await _guard(
        null, () => _repo.create(tripId, checkIn: checkIn, checkOut: checkOut, stayIds: stayIds, clientRequestId: clientRequestId),
        silent: const {TripEnquiryErrorTypes.enquiryLimit, TripEnquiryErrorTypes.tripDatesRequired});
    _readBatch(batch);
    if (batch != null) {
      _applyToPlan(batch.items);
      _changed(batch.items);
      NotificationService.askAtGoodMoment();
    }
    return batch;
  }

  // Similar stays: a step send refuses hosts that are not shortlisted, so shortlist first.
  Future<TripEnquiryBatch?> sendEnquiryFor(
    String tripId, {
    required DateTime checkIn,
    required DateTime checkOut,
    required List<String> stayIds,
    required Map<String, String> names,
    String? clientRequestId,
  }) async {
    if (stayIds.isEmpty) return null;
    const shortlist = TripShortlistRepository();
    const stepKey = TripEnquiryRepository.stayStepKey;
    final added = <String>[];
    Future<void> undoRows() async {
      for (final id in added) {
        try {
          await shortlist.remove(tripId, stepKey, id);
        } catch (_) {}
      }
    }

    final ok = await _guard(null, () async {
      for (final id in stayIds) {
        await shortlist.add(tripId, stepKey, id, ShortlistItem(stepKey: stepKey, kind: ShortlistKinds.stay, listingId: id, name: names[id] ?? ''));
        added.add(id);
      }
      return true;
    });
    if (ok != true) {
      await undoRows();
      return null;
    }
    final batch = await _guard(
        null, () => _repo.create(tripId, checkIn: checkIn, checkOut: checkOut, stayIds: stayIds, clientRequestId: clientRequestId),
        silent: const {TripEnquiryErrorTypes.enquiryLimit, TripEnquiryErrorTypes.tripDatesRequired});
    if (batch == null) await undoRows();
    _readBatch(batch);
    if (batch != null) {
      _applyToPlan(batch.items);
      _changed(batch.items);
      NotificationService.askAtGoodMoment();
    }
    return batch;
  }

  void _changed(Iterable<TripEnquiryModel> rows) {
    unawaited(MyEnquiryCountController.maybe?.refresh());
    final mine = MyEnquiriesController.maybe;
    if (mine == null) return;
    for (final r in rows) {
      mine.onRowChanged(r);
    }
  }

  void _one(TripEnquiryModel? row) {
    if (row != null) _changed([row]);
  }

  // Sends the stay host the plan's current places and people; the server allows three real refreshes per row.
  Future<bool> refreshContext(String enquiryId) async {
    final e = await _guard(enquiryId, () => _repo.refreshContext(enquiryId));
    if (e != null) _applyToPlan([e]);
    return e != null;
  }

  Future<void> refreshStayContexts(List<String> ids) async {
    for (final id in ids) {
      try {
        final e = await _repo.refreshContext(id);
        _applyToPlan([e]);
      } catch (_) {}
    }
  }

  Future<bool> withdraw(String enquiryId) async {
    final e = await _guard(enquiryId, () => _repo.withdraw(enquiryId));
    if (e != null) _applyToPlan([e]);
    _one(e);
    return e != null;
  }

  Future<TripEnquiryModel?> withdrawWithUndo(String enquiryId) async {
    final e = await _guard(enquiryId, () => _repo.withdraw(enquiryId, undo: true));
    if (e != null) _applyToPlan([e]);
    _one(e);
    return e;
  }

  Future<bool> undoWithdraw(String enquiryId) async {
    final e = await _guard(enquiryId, () => _repo.restore(enquiryId), silent: const {
      TripEnquiryErrorTypes.undoWindowOver,
      TripEnquiryErrorTypes.enquiryAlreadyOpen,
    });
    if (e == null) {
      if (lastErrorType == TripEnquiryErrorTypes.undoWindowOver || lastErrorType == TripEnquiryErrorTypes.enquiryAlreadyOpen) {
        AppToast.warning(TripStringsEnq.undoTooLate);
        unawaited(refreshOne(enquiryId));
      }
      return false;
    }
    _applyToPlan([e]);
    _one(e);
    return true;
  }

  Future<bool> cancel(String enquiryId, {String? reason}) async {
    final trimmed = reason?.trim();
    final e = await _guard(enquiryId, () => _repo.cancel(enquiryId, reason: trimmed == null || trimmed.isEmpty ? null : trimmed));
    if (e != null) _applyToPlan([e]);
    _one(e);
    return e != null;
  }

  Future<bool> closeRow(TripEnquiryModel row) async {
    if (!row.isOpen) return true;
    const quiet = {TripEnquiryErrorTypes.enquiryClosed, TripEnquiryErrorTypes.concurrent};
    Future<bool> run(TripEnquiryModel e) async {
      final res = await _guard(e.id, () => e.isBooked ? _repo.cancel(e.id) : _repo.withdraw(e.id), silent: quiet);
      if (res != null) _applyToPlan([res]);
      return res != null;
    }

    if (await run(row)) return true;
    if (!quiet.contains(lastErrorType)) return false;
    final said = lastErrorMessage;
    final fresh = await refreshOne(row.id);
    if (fresh == null) {
      AppToast.error(TripStrings.noNetwork);
      return false;
    }
    if (!fresh.isOpen) return true;
    if (fresh.isBooked == row.isBooked) {
      AppToast.warning(said ?? TripStrings.justChanged);
      return false;
    }
    return fresh.isBooked ? cancel(fresh.id) : withdraw(fresh.id);
  }

  Future<TripEnquiryModel?> accept(String enquiryId, String offerId, {bool closeOthers = true, String? replaceEnquiryId}) async {
    final e = await _guard(
      enquiryId,
      () => _repo.acceptOffer(enquiryId, offerId, closeOthers: closeOthers, replaceEnquiryId: replaceEnquiryId),
    );
    if (e != null) {
      _applyToPlan([e]);
      final trip = e.tripId;
      if ((closeOthers || replaceEnquiryId != null) && trip != null) unawaited(loadTripRows(trip));
    }
    _one(e);
    return e;
  }

  Future<bool> decline(String enquiryId, String offerId) async {
    final e = await _guard(enquiryId, () => _repo.declineOffer(enquiryId, offerId));
    if (e != null) _applyToPlan([e]);
    _one(e);
    return e != null;
  }

  Future<TripEnquiryModel?> acceptRevised(String enquiryId, String offerId) =>
      accept(enquiryId, offerId, closeOthers: false);

  Future<TripEnquiryModel?> refreshOne(String enquiryId) async {
    try {
      final e = await _repo.get(enquiryId);
      _applyToPlan([e]);
      return e;
    } catch (_) {
      return null;
    }
  }

  Future<TripEnquiryModel?> forConversation(String conversationId) async {
    try {
      final e = await _repo.byConversation(conversationId);
      if (e != null) _applyToPlan([e]);
      return e;
    } catch (_) {
      return null;
    }
  }
}
