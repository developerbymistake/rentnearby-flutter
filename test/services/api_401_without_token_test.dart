import 'dart:typed_data';

import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:bakhli/services/storage_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;

class _Unauthorized implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async =>
      ResponseBody.fromString('', 401);

  @override
  void close({bool force = false}) {}
}

class _Auth extends AuthController {
  int logouts = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> forceLogout({required LogoutReason reason}) async => logouts++;
}

void main() {
  late _Auth auth;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    Get.testMode = true;
    ApiService.init();
    ApiService.dio.httpClientAdapter = _Unauthorized();
    auth = Get.put<AuthController>(_Auth()) as _Auth;
  });

  tearDown(() async {
    await StorageService.clearToken();
    Get.reset();
  });

  Future<void> call() => expectLater(ApiService.get('/locations/context'), throwsA(isA<DioException>()));

  test('a 401 on a request without a token logs nobody out', () async {
    await call();
    expect(auth.logouts, 0);
  });

  test('a 401 on a request with a token ends the session', () async {
    await StorageService.saveToken('t');
    await call();
    expect(auth.logouts, 1);
  });
}
