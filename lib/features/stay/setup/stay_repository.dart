import 'package:dio/dio.dart';
import '../../../services/api_service.dart';
import '../../../utils/photo_upload/app_photo_pick.dart';
import '../../../utils/photo_upload/photo_check.dart';
import '../../owner_core/data/owner_api.dart';
import '../../owner_core/data/owner_result.dart';
import '../../owner_core/data/single_flight.dart';
import '../models/stay_owner_model.dart';

class StayRepository {
  const StayRepository();

  static final SingleFlight<StayOwnerModel?> _mine = SingleFlight();

  StayOwnerModel? _parse(Map<String, dynamic> res) {
    final data = res['data'];
    return data is Map<String, dynamic> ? StayOwnerModel.fromJson(data) : null;
  }

  Future<StayOwnerModel?> getMine() => _mine.run(() async => _parse(await ApiService.get('/stays/me')));

  Future<StayOwnerModel?> saveBasic(Map<String, dynamic> body) async =>
      _parse(await ApiService.put('/stays/me/basic', body));

  Future<void> uploadPhoto(String filePath, {void Function(int, int)? onProgress}) async {
    final formData = FormData.fromMap({
      'photo': await AppPhotoPick.multipart(filePath),
    });
    await ApiService.postFormData('/stays/me/photos', formData,
        onSendProgress: onProgress, receiveTimeout: PhotoCheck.onePhotoTimeout);
  }

  Future<void> replacePhoto(String photoId, String filePath, {void Function(int, int)? onProgress}) async {
    final formData = FormData.fromMap({
      'photo': await AppPhotoPick.multipart(filePath),
    });
    await ApiService.putFormData('/stays/me/photos/$photoId', formData,
        onSendProgress: onProgress, receiveTimeout: PhotoCheck.onePhotoTimeout);
  }

  Future<void> deletePhoto(String photoId) => ApiService.delete('/stays/me/photos/$photoId');

  Future<StayOwnerModel?> saveRooms(List<Map<String, dynamic>> rooms) async =>
      _parse(await ApiService.put('/stays/me/rooms', {'rooms': rooms}));

  Future<StayOwnerModel?> saveRules(Map<String, dynamic> body) async =>
      _parse(await ApiService.put('/stays/me/rules', body));

  Future<StayOwnerModel?> submit() async => _parse(await ApiService.post('/stays/me/submit', {}));

  Future<StayOwnerModel?> setAccepting(bool accepting) async =>
      _parse(await ApiService.put('/stays/me/accepting', {'acceptingGuests': accepting}));

  Future<StayOwnerModel?> updateRoomPrice(String roomId, int price) async =>
      _parse(await ApiService.put('/stays/me/rooms/$roomId/price', {'pricePerNight': price}));

  Future<StayOwnerModel?> saveShareDetails({String? upiId, String? whatsAppNumber}) async =>
      _parse(await ApiService.put('/stays/me/share-details', {
        'upiId': ?upiId,
        'whatsAppNumber': ?whatsAppNumber,
      }));

  Future<OwnerResult<void>> deleteHiddenRoom(String roomId) => OwnerApi.delete('/stays/me/rooms/$roomId');

  Future<OwnerResult<void>> deleteHiddenPhoto(String photoId) => OwnerApi.delete('/stays/me/photos/$photoId');

  Future<void> deleteStay() => ApiService.delete('/stays/me');
}
