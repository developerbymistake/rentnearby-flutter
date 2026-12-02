import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/features/owner_core/data/owner_cache.dart';
import 'package:bakhli/features/owner_core/session/owner_session_hooks.dart';
import 'package:bakhli/features/taxi/models/taxi_owner_model.dart';
import 'package:bakhli/features/taxi/setup/taxi_repository.dart';
import 'package:bakhli/features/taxi/setup/taxi_setup_controller.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response, FormData, MultipartFile;

import '../../support/owner_fakes.dart';
import 'core/taxi_fixtures.dart';

class _Api implements HttpClientAdapter {
  _Api(this.reply);
  final String reply;
  final List<RequestOptions> seen = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    seen.add(options);
    return ResponseBody.fromString(reply, 201, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType]
    });
  }

  @override
  void close({bool force = false}) {}
}

DioException _network() => DioException(requestOptions: RequestOptions(path: '/taxis/me/photos'), type: DioExceptionType.connectionError);

DioException _server(int code, String type, String message) => DioException(
      requestOptions: RequestOptions(path: '/taxis/me/plate-photo'),
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: RequestOptions(path: '/taxis/me/plate-photo'),
        statusCode: code,
        data: {
          'success': false,
          'error': {'type': type, 'message': message},
        },
      ),
    );

class _Repo extends TaxiRepository {
  _Repo();

  int addCalls = 0;
  int coverCalls = 0;
  int deleteCalls = 0;
  int plateCalls = 0;
  int loads = 0;
  final List<String> paths = [];
  Object? addError;
  Object? plateError;
  Completer<void>? hold;
  TaxiOwnerModel? mine;
  bool createdFirst = false;

  @override
  Future<TaxiOwnerModel?> getMine() async {
    loads++;
    return mine;
  }

  @override
  Future<TaxiPhotoList> addPhoto(String filePath, {void Function(int, int)? onProgress}) async {
    addCalls++;
    paths.add(filePath);
    final h = hold;
    if (h != null) await h.future;
    if (addError != null) throw addError!;
    const created = TaxiPhotoItem(id: 'p2', url: 'https://res.cloudinary.com/x/new.jpg');
    const old = TaxiPhotoItem(id: 'p1', url: 'https://res.cloudinary.com/x/old.jpg');
    return TaxiPhotoList(
      photos: createdFirst ? const [created] : const [old, created],
      cover: createdFirst ? created.url : old.url,
      createdId: created.id,
      createdUrl: created.url,
    );
  }

  @override
  Future<TaxiPhotoList> makeCover(String photoId) async {
    coverCalls++;
    return const TaxiPhotoList(
      photos: [TaxiPhotoItem(id: 'p2', url: 'https://res.cloudinary.com/x/new.jpg'), TaxiPhotoItem(id: 'p1', url: 'https://res.cloudinary.com/x/old.jpg')],
      cover: 'https://res.cloudinary.com/x/new.jpg',
    );
  }

  @override
  Future<TaxiPhotoList> deletePhoto(String photoId) async {
    deleteCalls++;
    return const TaxiPhotoList();
  }

  @override
  Future<TaxiPhotoResult> uploadPlatePhoto(String filePath, {void Function(int, int)? onProgress}) async {
    plateCalls++;
    if (plateError != null) throw plateError!;
    return const TaxiPhotoResult(photoUrl: 'https://res.cloudinary.com/x/plate.jpg', status: 'PendingReview');
  }
}

TaxiSetupController _ctrl(_Repo repo) {
  Get.reset();
  Get.testMode = true;
  return TaxiSetupController(repo: repo);
}

void main() {
  setUpAll(() => initTestStorage('taxi_photo_controller'));
  tearDown(resetOwnerTestState);

  group('TaxiRepository taxi photos', () {
    late File file;
    setUp(() {
      file = File('${Directory.systemTemp.createTempSync('taxi_display').path}/taxi.jpg')..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0]);
      ApiService.init();
    });

    _Api use(String reply) {
      final api = _Api(reply);
      ApiService.dio.httpClientAdapter = api;
      return api;
    }

    const body = '{"data": {"photos": [{"id": "a", "url": "https://res.cloudinary.com/x/a.jpg"}, {"id": "b", "url": "https://res.cloudinary.com/x/b.jpg"}], '
        '"displayPhotoUrl": "https://res.cloudinary.com/x/a.jpg", "created": {"photoId": "b", "photoUrl": "https://res.cloudinary.com/x/b.jpg"}}}';

    test('addPhoto posts multipart to /taxis/me/photos and reads the list, cover and created photo', () async {
      final api = use(body);
      final res = await const TaxiRepository().addPhoto(file.path);
      expect(api.seen.single.method, 'POST');
      expect(api.seen.single.path, '/taxis/me/photos');
      expect((api.seen.single.data as FormData).files.single.key, 'photo');
      expect(res.photos.map((p) => p.id), ['a', 'b']);
      expect(res.cover, 'https://res.cloudinary.com/x/a.jpg');
      expect(res.createdId, 'b');
      expect(res.createdUrl, 'https://res.cloudinary.com/x/b.jpg');
    });

    test('deletePhoto uses DELETE /taxis/me/photos/{id}', () async {
      final api = use(body);
      await const TaxiRepository().deletePhoto('b');
      expect(api.seen.single.method, 'DELETE');
      expect(api.seen.single.path, '/taxis/me/photos/b');
    });

    test('makeCover uses PUT /taxis/me/photos/{id}/cover', () async {
      final api = use(body);
      await const TaxiRepository().makeCover('b');
      expect(api.seen.single.method, 'PUT');
      expect(api.seen.single.path, '/taxis/me/photos/b/cover');
    });

    test('the old single display-photo route is never called', () async {
      final api = use(body);
      await const TaxiRepository().addPhoto(file.path);
      expect(api.seen.any((o) => o.path.contains('display-photo')), isFalse);
    });

    test('a non-map data gives an empty list', () async {
      for (final reply in ['{"data": "x"}', '{"data": null}', '{"data": [1]}', '{}']) {
        use(reply);
        final res = await const TaxiRepository().addPhoto(file.path);
        expect(res.photos, isEmpty, reason: reply);
        expect(res.createdId, isNull, reason: reply);
      }
    });
  });

  group('TaxiOwnerModel.displayPhotos', () {
    test('parses the ordered list and skips broken rows', () {
      final m = TaxiOwnerModel.fromJson(taxiJson()
        ..['displayPhotos'] = [
          {'id': 'a', 'url': 'https://res.cloudinary.com/x/a.jpg'},
          {'id': '', 'url': 'https://res.cloudinary.com/x/b.jpg'},
          {'id': 'c'},
          'x',
        ]);
      expect(m.displayPhotos.map((p) => p.id), ['a']);
    });

    test('missing list is empty', () {
      expect(TaxiOwnerModel.fromJson(taxiJson()).displayPhotos, isEmpty);
    });
  });

  group('TaxiSetupController.uploadDisplayPhoto (hub Manage)', () {
    test('adds the photo, makes it the cover and loads', () async {
      final repo = _Repo();
      final c = _ctrl(repo);
      final res = await c.uploadDisplayPhoto('/tmp/a.jpg');
      expect(res?.photoUrl, 'https://res.cloudinary.com/x/new.jpg');
      expect(repo.addCalls, 1);
      expect(repo.coverCalls, 1);
      expect(repo.paths.single, '/tmp/a.jpg');
      expect(repo.loads, 1);
      expect(c.displayUploading.value, isFalse);
    });

    test('a first photo is already the cover: no cover call', () async {
      final repo = _Repo()..createdFirst = true;
      final c = _ctrl(repo);
      expect(await c.uploadDisplayPhoto('/tmp/a.jpg', reload: false), isNotNull);
      expect(repo.coverCalls, 0);
      expect(repo.loads, 0);
    });

    test('network error: 3 attempts then null', () async {
      final repo = _Repo()..addError = _network();
      final c = _ctrl(repo);
      expect(await c.uploadDisplayPhoto('/tmp/a.jpg'), isNull);
      expect(repo.addCalls, 3);
      expect(c.displayUploading.value, isFalse);
    }, timeout: const Timeout(Duration(seconds: 20)));

    test('limit 409 TaxiPhotoLimit: 1 attempt, type and message set', () async {
      final repo = _Repo()..addError = _server(409, TaxiSetupController.photoLimitType, 'You can add up to 4 taxi photos.');
      final c = _ctrl(repo);
      expect(await c.uploadDisplayPhoto('/tmp/a.jpg'), isNull);
      expect(repo.addCalls, 1);
      expect(c.lastErrorType, TaxiSetupController.photoLimitType);
      expect(c.lastErrorMessage, 'You can add up to 4 taxi photos.');
    });

    test('a second call while the first runs returns null without calling the repo', () async {
      final repo = _Repo()..hold = Completer<void>();
      final c = _ctrl(repo);
      final first = c.uploadDisplayPhoto('/tmp/a.jpg');
      await Future<void>.delayed(Duration.zero);
      expect(c.displayUploading.value, isTrue);
      expect(await c.uploadDisplayPhoto('/tmp/b.jpg'), isNull);
      expect(repo.addCalls, 1);
      repo.hold!.complete();
      expect(await first, isNotNull);
      expect(c.displayUploading.value, isFalse);
    });
  });

  group('TaxiSetupController photo list', () {
    test('addPhoto limit error is typed', () async {
      final repo = _Repo()..addError = _server(409, TaxiSetupController.photoLimitType, 'You can add up to 4 taxi photos.');
      final c = _ctrl(repo);
      expect(await c.addPhoto('/tmp/a.jpg'), isNull);
      expect(c.lastErrorType, TaxiSetupController.photoLimitType);
    });

    test('deletePhoto and makeCover pass through', () async {
      final repo = _Repo();
      final c = _ctrl(repo);
      expect(await c.deletePhoto('p1'), isNotNull);
      expect(await c.makeCover('p2'), isNotNull);
      expect(repo.deleteCalls, 1);
      expect(repo.coverCalls, 1);
    });
  });

  test('uploadPlatePhoto 409 TaxiProofLocked returns null with the type set, one attempt', () async {
    final repo = _Repo()..plateError = _server(409, TaxiSetupController.proofLockedType, 'Your number plate photo is verified and cannot be changed.');
    final c = _ctrl(repo);
    expect(await c.uploadPlatePhoto('/tmp/p.jpg'), isNull);
    expect(c.lastErrorType, TaxiSetupController.proofLockedType);
    expect(repo.plateCalls, 1);
  });

  test('clear resets taxi, hasLoaded and displayUploading', () {
    final c = _ctrl(_Repo());
    c.taxi.value = TaxiOwnerModel.fromJson(taxiJson()..['displayPhotoUrl'] = 'https://x.test/d.jpg');
    c.hasLoaded.value = true;
    c.displayUploading.value = true;
    c.clear();
    expect(c.taxi.value, isNull);
    expect(c.hasLoaded.value, isFalse);
    expect(c.displayUploading.value, isFalse);
  });

  test('logout wipe removes the cached taxi with both photo urls', () async {
    OwnerCache.write('user-a', OwnerCacheKeys.listing, taxiJson()
      ..['platePhotoUrl'] = 'https://x.test/plate.jpg'
      ..['displayPhotoUrl'] = 'https://x.test/display.jpg');
    expect(OwnerCache.read('user-a', OwnerCacheKeys.listing)?['displayPhotoUrl'], 'https://x.test/display.jpg');
    await OwnerSessionHooks.onLogout(LogoutReason.explicitLogout, 'user-a');
    expect(OwnerCache.read('user-a', OwnerCacheKeys.listing), isNull);
  });
}
