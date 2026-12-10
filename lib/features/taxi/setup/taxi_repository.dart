import 'package:dio/dio.dart';
import '../../../services/api_service.dart';
import '../../../utils/photo_upload/app_photo_pick.dart';
import '../../../utils/photo_upload/photo_check.dart';
import '../../../utils/photo_url.dart';
import '../models/taxi_owner_model.dart';

class TaxiPhotoResult {
  final String? photoUrl;
  final String? status;
  const TaxiPhotoResult({this.photoUrl, this.status});
}

class TaxiPhotoList {
  final List<TaxiPhotoItem> photos;
  final String? cover;
  final String? createdId;
  final String? createdUrl;
  const TaxiPhotoList({this.photos = const [], this.cover, this.createdId, this.createdUrl});

  factory TaxiPhotoList.parse(Map<String, dynamic> res) {
    final data = res['data'];
    if (data is! Map<String, dynamic>) return const TaxiPhotoList();
    final created = data['created'];
    return TaxiPhotoList(
      photos: TaxiPhotoItem.listOf(data['photos']),
      cover: PhotoUrl.parse(data['displayPhotoUrl']),
      createdId: created is Map ? created['photoId']?.toString() : null,
      createdUrl: created is Map ? PhotoUrl.parse(created['photoUrl']) : null,
    );
  }
}

class TaxiRepository {
  const TaxiRepository();

  TaxiOwnerModel? _parse(Map<String, dynamic> res) {
    final data = res['data'];
    return data is Map<String, dynamic> ? TaxiOwnerModel.fromJson(data) : null;
  }

  Future<TaxiOwnerModel?> getMine() async => _parse(await ApiService.get('/taxis/me'));

  Future<TaxiOwnerModel?> saveBasic(Map<String, dynamic> body) async =>
      _parse(await ApiService.put('/taxis/me/basic', body));

  Future<TaxiPhotoResult> uploadPlatePhoto(String filePath, {void Function(int, int)? onProgress}) async {
    final formData = FormData.fromMap({
      'photo': await AppPhotoPick.multipart(filePath),
    });
    final res = await ApiService.postFormData('/taxis/me/plate-photo', formData,
        onSendProgress: onProgress, receiveTimeout: PhotoCheck.onePhotoTimeout);
    final data = res['data'];
    if (data is Map<String, dynamic>) {
      return TaxiPhotoResult(photoUrl: data['photoUrl'] as String?, status: data['status'] as String?);
    }
    return const TaxiPhotoResult();
  }

  Future<TaxiPhotoList> addPhoto(String filePath, {void Function(int, int)? onProgress}) async {
    final formData = FormData.fromMap({
      'photo': await AppPhotoPick.multipart(filePath),
    });
    return TaxiPhotoList.parse(await ApiService.postFormData('/taxis/me/photos', formData,
        onSendProgress: onProgress, receiveTimeout: PhotoCheck.onePhotoTimeout));
  }

  // Same id and place; a refusal leaves the old photo on the server.
  Future<TaxiPhotoList> replacePhoto(String photoId, String filePath, {void Function(int, int)? onProgress}) async {
    final formData = FormData.fromMap({
      'photo': await AppPhotoPick.multipart(filePath),
    });
    return TaxiPhotoList.parse(await ApiService.putFormData('/taxis/me/photos/${Uri.encodeComponent(photoId)}', formData,
        onSendProgress: onProgress, receiveTimeout: PhotoCheck.onePhotoTimeout));
  }

  Future<TaxiPhotoList> deletePhoto(String photoId) async =>
      TaxiPhotoList.parse(await ApiService.deleteJson('/taxis/me/photos/${Uri.encodeComponent(photoId)}'));

  Future<TaxiPhotoList> makeCover(String photoId) async =>
      TaxiPhotoList.parse(await ApiService.put('/taxis/me/photos/${Uri.encodeComponent(photoId)}/cover', const {}));

  Future<TaxiOwnerModel?> saveRoutes(List<Map<String, dynamic>> routes) async =>
      _parse(await ApiService.put('/taxis/me/routes', {'routes': routes}));

  Future<TaxiOwnerModel?> updateFare(String routeId, int fare) async =>
      _parse(await ApiService.put('/taxis/me/routes/$routeId/fare', {'fare': fare}));

  Future<TaxiOwnerModel?> updateLocalRate({int? dayRate, int? kmPerDay}) async =>
      _parse(await ApiService.put('/taxis/me/local-rate', {'dayRate': dayRate, 'kmPerDay': kmPerDay}));

  Future<TaxiOwnerModel?> submit() async => _parse(await ApiService.post('/taxis/me/submit', {}));

  Future<TaxiOwnerModel?> setAvailable(bool available) async =>
      _parse(await ApiService.put('/taxis/me/availability', {'isAvailable': available}));

  Future<void> deleteTaxi() => ApiService.delete('/taxis/me');

  Future<void> deleteHiddenRoute(String routeId) => ApiService.delete('/taxis/me/routes/$routeId');
}
