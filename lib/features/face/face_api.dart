import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart' show DioMediaType, FormData, MultipartFile;

import '../../services/api_service.dart';
import '../buddy/shared/buddy_api_base.dart';
import '../buddy/shared/buddy_json.dart';
import '../buddy/shared/buddy_result.dart';
import 'face_models.dart';
import 'face_tuning.dart';

/// One capture, ready to send: the frames in capture order and the `meta` part of CONTRACT_B 0.4.
class FaceUpload {
  const FaceUpload({
    required this.sessionId,
    required this.attempt,
    required this.frames,
    required this.meta,
  });

  final String sessionId;
  final int attempt;
  final List<Uint8List> frames;
  final Map<String, dynamic> meta;

  String get idempotencyKey => '$sessionId:$attempt';
}

abstract class FaceApi {
  Future<BuddyResult<FaceStatusInfo>> status();
  Future<BuddyResult<FaceSession>> createSession(String deviceId);

  /// 202 with the check id; never a verdict.
  Future<BuddyResult<String>> sendFrames(FaceUpload upload);
  Future<BuddyResult<FaceCheckInfo>> check(String checkId);
}

class HttpFaceApi implements FaceApi {
  const HttpFaceApi();

  static const String _base = '/face';

  @override
  Future<BuddyResult<FaceStatusInfo>> status() => BuddyApiBase.run(
    () async => FaceStatusInfo.fromJson(
      BuddyApiBase.dataOf(
        await BuddyApiBase.read(() => ApiService.get('$_base/status')),
      ),
    ),
  );

  @override
  Future<BuddyResult<FaceSession>> createSession(String deviceId) =>
      BuddyApiBase.run(() async {
        final res = await ApiService.post('$_base/sessions', {
          'deviceId': deviceId,
        });
        final session = FaceSession.tryParse(BuddyApiBase.dataOf(res));
        if (session == null) throw const FormatException('session');
        return session;
      });

  @override
  Future<BuddyResult<String>> sendFrames(FaceUpload upload) =>
      BuddyApiBase.run(() async {
        final form = FormData();
        for (var i = 0; i < upload.frames.length; i++) {
          form.files.add(
            MapEntry(
              'frame[]',
              MultipartFile.fromBytes(
                upload.frames[i],
                filename: 'f$i.jpg',
                contentType: DioMediaType('image', 'jpeg'),
              ),
            ),
          );
        }
        form.fields.add(MapEntry('meta', jsonEncode(upload.meta)));
        final res = await ApiService.postFormData(
          '$_base/sessions/${upload.sessionId}/frames',
          form,
          headers: {'Idempotency-Key': upload.idempotencyKey},
          timeout: FaceTuning.uploadTimeout,
        );
        final id = BuddyJson.strOrNull(BuddyApiBase.dataOf(res)['checkId']);
        if (id == null || id.isEmpty) throw const FormatException('checkId');
        return id;
      });

  @override
  Future<BuddyResult<FaceCheckInfo>> check(String checkId) => BuddyApiBase.run(
    () async => FaceCheckInfo.fromJson(
      BuddyApiBase.dataOf(
        await BuddyApiBase.read(() => ApiService.get('$_base/checks/$checkId')),
      ),
    ),
  );
}
