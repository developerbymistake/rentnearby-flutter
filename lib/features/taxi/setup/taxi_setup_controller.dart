import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../controllers/auth_controller.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/dio_error_mapper.dart';
import '../../taxi_driver/strings/taxi_photo_strings.dart';
import '../models/taxi_owner_model.dart';
import '../taxi_status_sync.dart';
import 'taxi_repository.dart';

class TaxiSetupController extends GetxController {
  static TaxiSetupController ensure() =>
      Get.isRegistered<TaxiSetupController>() ? Get.find<TaxiSetupController>() : Get.put(TaxiSetupController());

  // ignore: prefer_initializing_formals
  TaxiSetupController({TaxiRepository repo = const TaxiRepository()}) : _repo = repo;

  final TaxiRepository _repo;
  final taxi = Rxn<TaxiOwnerModel>();
  final isLoading = false.obs;
  final hasLoaded = false.obs;
  final loadFailed = false.obs;
  final isSaving = false.obs;
  final displayUploading = false.obs;
  bool mainBelow = false;
  String? lastErrorType;
  String? lastErrorMessage;
  int? lastErrorStatus;
  Map<String, dynamic> lastErrorData = const {};
  static const routeLimitType = 'TaxiRouteLimit';
  static const proofLockedType = 'TaxiProofLocked';

  static const cipherUnavailableMessage = 'Licence details cannot be saved right now. Try again later.';

  static const _taxiErrorTypes = {
    'TaxiStepLocked',
    'TaxiLocked',
    'TaxiNotApproved',
    'TaxiAlreadyExists',
    'TaxiRouteLimit',
    'TaxiRouteCityInvalid',
    'TaxiPlateTaken',
    'TaxiBaseOutsideDistrict',
    'TaxiIdentityRequired',
    'IdentityCipherNotConfigured',
    'TaxiPhotoLimit',
  };

  void clear() {
    taxi.value = null;
    hasLoaded.value = false;
    displayUploading.value = false;
  }

  Future<bool> load() async {
    try {
      isLoading.value = true;
      taxi.value = await _repo.getMine();
      hasLoaded.value = true;
      loadFailed.value = false;
      return true;
    } catch (e) {
      loadFailed.value = !hasLoaded.value;
      _handleError(e, 'Could not load your taxi.');
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> saveBasic(Map<String, dynamic> body) =>
      _mutate(() => _repo.saveBasic(body), 'Could not save details.');

  Future<bool> saveRoutes(List<Map<String, dynamic>> routes, {bool quietLimit = false}) =>
      _mutate(() => _repo.saveRoutes(routes), 'Could not save routes.', quietTypes: quietLimit ? const {routeLimitType} : const {});

  Future<bool> updateFare(String routeId, int fare) =>
      _mutate(() => _repo.updateFare(routeId, fare), 'Could not update the fare.');

  Future<bool> saveLocalRate({int? dayRate, int? kmPerDay}) =>
      _mutate(() => _repo.updateLocalRate(dayRate: dayRate, kmPerDay: kmPerDay), 'Could not save the rate.');

  Future<bool> submit() => _mutate(_repo.submit, 'Could not submit your taxi.', awaitProfile: true);

  Future<bool> setAvailable(bool available) =>
      _mutate(() => _repo.setAvailable(available), 'Could not update your taxi.');

  Future<bool> deleteTaxi() async {
    if (isSaving.value) return false;
    try {
      isSaving.value = true;
      await _repo.deleteTaxi();
      taxi.value = null;
      await _afterChange(awaitProfile: false);
      AppToast.success('Taxi deleted.');
      return true;
    } catch (e) {
      _handleError(e, 'Could not delete your taxi.');
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<TaxiPhotoResult?> uploadPlatePhoto(String filePath, {void Function(int, int)? onProgress}) async {
    const maxAttempts = 3;
    var attempt = 0;
    dynamic lastError;
    while (attempt < maxAttempts) {
      attempt++;
      try {
        return await _repo.uploadPlatePhoto(filePath, onProgress: onProgress);
      } catch (e) {
        lastError = e;
        if (!DioErrorMapper.isNetworkError(e)) break;
        if (attempt < maxAttempts) await Future.delayed(Duration(seconds: attempt));
      }
    }
    _handleError(lastError, TaxiPhotoStrings.couldNotUpload, quietTypes: const {proofLockedType});
    return null;
  }

  static const photoLimitType = 'TaxiPhotoLimit';

  Future<T?> _retry<T>(Future<T> Function() call,
      {String fallback = TaxiPhotoStrings.couldNotUpload, Set<String> quietTypes = const {}, Set<int> quietStatuses = const {}, bool Function(dynamic)? retryIf}) async {
    const maxAttempts = 3;
    var attempt = 0;
    dynamic lastError;
    lastErrorType = null;
    lastErrorMessage = null;
    lastErrorStatus = null;
    while (attempt < maxAttempts) {
      attempt++;
      try {
        return await call();
      } catch (e) {
        lastError = e;
        if (!(retryIf ?? DioErrorMapper.isNetworkError)(e)) break;
        if (attempt < maxAttempts) await Future.delayed(Duration(seconds: attempt));
      }
    }
    lastErrorStatus = lastError is DioException ? lastError.response?.statusCode : null;
    if (quietStatuses.contains(lastErrorStatus)) return null;
    _handleError(lastError, fallback, quietTypes: quietTypes);
    return null;
  }

  Future<TaxiPhotoList?> addPhoto(String filePath, {void Function(int, int)? onProgress}) =>
      _retry(() => _repo.addPhoto(filePath, onProgress: onProgress), quietTypes: const {photoLimitType}, retryIf: DioErrorMapper.isUnsent);

  Future<TaxiPhotoList?> replacePhoto(String photoId, String filePath, {void Function(int, int)? onProgress}) =>
      _retry(() => _repo.replacePhoto(photoId, filePath, onProgress: onProgress), retryIf: DioErrorMapper.isUnsent, quietStatuses: const {404});

  Future<TaxiPhotoList?> deletePhoto(String photoId) => _retry(() => _repo.deletePhoto(photoId), fallback: TaxiPhotoStrings.couldNotSave);

  Future<TaxiPhotoList?> makeCover(String photoId) => _retry(() => _repo.makeCover(photoId), fallback: TaxiPhotoStrings.couldNotSave);

  // Hub "Manage": the new photo is added and becomes the cover travellers see.
  Future<TaxiPhotoResult?> uploadDisplayPhoto(String filePath, {void Function(int, int)? onProgress, bool reload = true}) async {
    if (displayUploading.value) return null;
    displayUploading.value = true;
    try {
      final old = taxi.value?.displayPhotoUrl;
      final added = await _retry(() => _repo.addPhoto(filePath, onProgress: onProgress),
          quietTypes: const {photoLimitType}, retryIf: DioErrorMapper.isUnsent);
      final id = added?.createdId;
      if (added == null || id == null) return null;
      final covered = added.photos.isNotEmpty && added.photos.first.id == id ? added : await _retry(() => _repo.makeCover(id));
      if (reload) await load();
      final url = covered?.cover ?? added.createdUrl;
      if (old != null && old != url) _evict(old);
      TaxiStatusSync.refreshLists();
      return TaxiPhotoResult(photoUrl: url);
    } finally {
      displayUploading.value = false;
    }
  }

  static void evictPhoto(String url) => _evict(url);

  static void _evict(String url) {
    CachedNetworkImage.evictFromCache(url).catchError((_) => false);
  }

  Future<bool> _mutate(Future<TaxiOwnerModel?> Function() call, String fallback, {bool awaitProfile = false, Set<String> quietTypes = const {}}) async {
    if (isSaving.value) return false;
    lastErrorType = null;
    lastErrorMessage = null;
    lastErrorData = const {};
    try {
      isSaving.value = true;
      final updated = await call();
      taxi.value = updated ?? await _repo.getMine();
      await _afterChange(awaitProfile: awaitProfile);
      return true;
    } catch (e) {
      _handleError(e, fallback, quietTypes: quietTypes);
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> _afterChange({required bool awaitProfile}) async {
    final refresh = Get.find<AuthController>().refreshProfile();
    if (awaitProfile) await refresh;
    TaxiStatusSync.refreshLists();
  }

  void _handleError(dynamic e, String fallback, {Set<String> quietTypes = const {}}) {
    lastErrorType = DioErrorMapper.errorType(e);
    lastErrorMessage = DioErrorMapper.serverMessage(e);
    final body = e is DioException ? e.response?.data : null;
    final data = body is Map ? body['data'] : null;
    lastErrorData = data is Map<String, dynamic> ? data : const {};
    if (e is DioException && e.response?.statusCode == 401) return;
    if (quietTypes.contains(lastErrorType)) return;
    if (lastErrorType == 'OnboardingClosed') return;
    if (lastErrorType == 'IdentityCipherNotConfigured') {
      AppToast.warning(cipherUnavailableMessage);
      return;
    }
    if (_taxiErrorTypes.contains(lastErrorType)) {
      AppToast.warning(DioErrorMapper.toMessage(e, fallback, showRawMessageForStatusCodes: const {400, 409}));
      return;
    }
    AppToast.error(DioErrorMapper.toMessage(e, fallback));
  }
}
