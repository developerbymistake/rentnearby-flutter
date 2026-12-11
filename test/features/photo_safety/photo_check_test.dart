import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/profile_photo_controller.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_photos.dart';
import 'package:bakhli/features/social/a/photos/photos_page.dart';
import 'package:bakhli/features/social/a/photos/photos_strings.dart';
import 'package:bakhli/screens/onboarding_screen.dart';
import 'package:bakhli/screens/profile_photo_screen.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:bakhli/utils/photo_upload/photo_check.dart';
import 'package:bakhli/widgets/photo_wait.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response, FormData, MultipartFile;

import '../../support/buddy_render.dart';
import '../../support/onboarding_walk.dart';
import '../../support/real_phone.dart';
import '../social/shared/social_test_support.dart';

const _shotKey = ValueKey('photo_screens_root');

DioException _refusal(int status, String type, String message, {Map<String, dynamic>? data}) {
  final req = RequestOptions(path: '/users/me/photos');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: req, statusCode: status, data: {
      'success': false,
      'data': data,
      'error': {'type': type, 'message': message},
    }),
  );
}

DioException _rejected([List<String>? names]) =>
    _refusal(422, 'PhotoRejected', PhotoCheck.rejected, data: names == null ? null : {'photos': names});

Directory? _tmp;
var _seq = 0;
List<String> _files(int n) {
  _tmp ??= Directory.systemTemp.createTempSync('photo_check');
  return [
    for (var i = 0; i < n; i++)
      (File('${_tmp!.path}/p${_seq++}.jpg')..writeAsBytesSync([...File('assets/images/design/hotel/hotel_1.png').readAsBytesSync(), _seq])).path,
  ];
}

class _Send {
  final plans = <List<Map<String, String>>>[];
  final sent = <Map<String, String>>[];
  Object? error;
  Completer<void>? hold;

  UserPhotosController controller({List<PhotoItem> stored = const []}) => UserPhotosController(
        fetch: () async => stored,
        send: (plan, files, onProgress) async {
          plans.add(plan);
          sent.add(Map.of(files));
          onProgress(10, 10);
          await hold?.future;
          if (error != null) throw error!;
          return {'data': null};
        },
      );
}

Widget _tile(PhotoItem it) => ColoredBox(color: it.localPath == null ? const Color(0xFF7DD3FC) : const Color(0xFF86EFAC));

Future<void> _open(WidgetTester t, Widget screen, {Size size = const Size(360, 800), double textScale = 1.0}) async {
  await t.pumpWidget(const SizedBox.shrink());
  await pumpPhone(t, RepaintBoundary(key: _shotKey, child: screen), size: size, textScale: textScale, toastHost: true);
  await settle(t);
}

Future<void> _shot(WidgetTester t, String name) async {
  final view = t.binding.renderViews.first;
  await t.runAsync(() async {
    final layer = view.debugLayer! as OffsetLayer;
    final image = await layer.toImage(Offset.zero & (view.size * t.view.devicePixelRatio));
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/photo_screens/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f, warnIfMissed: false);
  await settle(t);
}

Future<UserPhotosController> _onboardingPhotos(WidgetTester t, _Send send, {Size size = const Size(360, 800), double textScale = 1.0}) async {
  final photos = send.controller();
  await _open(t, OnboardingScreen(photos: photos), size: size, textScale: textScale);
  await OnboardingWalk.toFinish(t);
  await _tap(t, OnboardingWalk.finish);
  return photos;
}

Finder _slot(int i) => find.byType(PhotoSlot).at(i);
Finder _refusedOn(int i) => find.descendant(of: _slot(i), matching: find.byKey(PhotoSlot.refusedKey));

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    putSeeker(profileCompleted: false);
    putFakeLocation();
    PhotosBody.imageOverride = _tile;
  });
  tearDown(() {
    PhotosBody.imageOverride = null;
    Get.reset();
  });

  testWidgets('onboarding: Please wait while uploading; nothing can be pressed twice and Back does nothing', (t) async {
    installServer();
    final send = _Send()..hold = Completer<void>();
    final photos = await _onboardingPhotos(t, send);
    photos.add(_files(2));
    await settle(t);
    await _shot(t, 'onboarding_ready');
    await _tap(t, OnboardingWalk.finish);

    expect(find.byType(PhotoWaitOverlay), findsOneWidget);
    expect(find.text(PhotoWaitOverlay.title), findsOneWidget);
    expect(find.text(PhotoWaitOverlay.uploadingMany), findsOneWidget);
    await _shot(t, 'onboarding_loading');

    await t.tap(find.byKey(OnbBottom.buttonKey), warnIfMissed: false);
    expect(find.byKey(PhotoSlot.closeKey), findsNothing);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(send.plans, hasLength(1));
    expect(photos.count, 2);
    expect(find.text(PhotosStrings.onboardTitle), findsOneWidget);

    send.error = _rejected(['new1']);
    send.hold!.complete();
    await settle(t);
    expect(find.byType(PhotoWaitOverlay), findsNothing);
    await drain(t);
  });

  testWidgets('onboarding: the refused photo alone says so; replacing it sends again', (t) async {
    final server = installServer();
    final send = _Send()..error = _rejected(['new2']);
    final photos = await _onboardingPhotos(t, send);
    photos.add(_files(3));
    await settle(t);
    final kept = photos.items[0].localPath;
    await _tap(t, OnboardingWalk.finish);

    expect(_refusedOn(0), findsNothing);
    expect(_refusedOn(1), findsOneWidget);
    expect(_refusedOn(2), findsNothing);
    expect(find.text(PhotosStrings.tryAgain), findsNothing);
    expect(t.widget<OnbPrimaryButton>(OnboardingWalk.finish).enabled, isFalse);
    expect(find.text(PhotosStrings.hint), findsNothing);
    expect(server.calls('PUT', '/social/me/onboarding'), isEmpty);
    await _shot(t, 'onboarding_rejected_one');

    send.error = null;
    final fresh = _files(1).single;
    photos.replaceAt(1, fresh);
    await settle(t);
    expect(find.byKey(PhotoSlot.refusedKey), findsNothing);
    expect(photos.items[0].localPath, kept);
    expect(t.widget<OnbPrimaryButton>(OnboardingWalk.finish).enabled, isTrue);
    await _tap(t, OnboardingWalk.finish);
    expect(send.sent.last.values, contains(fresh));
    await drain(t);
  });

  testWidgets('onboarding: two refused photos, small phone with large text', (t) async {
    installServer();
    final send = _Send()..error = _rejected(['new1', 'new3']);
    final photos = await _onboardingPhotos(t, send, size: const Size(320, 640), textScale: 1.3);
    photos.add(_files(3));
    await settle(t);
    await _tap(t, OnboardingWalk.finish);
    expect(_refusedOn(0), findsOneWidget);
    expect(_refusedOn(1), findsNothing);
    expect(_refusedOn(2), findsOneWidget);
    await t.ensureVisible(_slot(2));
    await settle(t);
    expect(t.takeException(), isNull);
    await _shot(t, 'onboarding_rejected_two_small');
    await drain(t);
  });

  testWidgets('photos page: Please wait while saving, then the refused new photo is marked', (t) async {
    installServer();
    final send = _Send()..hold = Completer<void>();
    final photos = send.controller(stored: const [PhotoItem(id: 'a', url: 'https://x/a.jpg'), PhotoItem(id: 'b', url: 'https://x/b.jpg')]);
    await _open(t, PhotosPage(controller: photos));
    photos.replaceAt(1, _files(1).single);
    await settle(t);
    await _tap(t, find.text(PhotosStrings.saveButton));
    expect(find.byType(PhotoWaitOverlay), findsOneWidget);
    await _shot(t, 'photos_page_loading');
    send.error = _rejected(['new1']);
    send.hold!.complete();
    await settle(t);
    expect(find.byType(PhotoWaitOverlay), findsNothing);
    expect(_refusedOn(0), findsNothing);
    expect(_refusedOn(1), findsOneWidget);
    expect(photos.canSave, isFalse);
    await _shot(t, 'photos_page_rejected');
    await drain(t);
  });

  testWidgets('profile photo gate: Please wait, then the refused picture is kept, marked and never sent again', (t) async {
    installServer();
    final hold = Completer<void>();
    var calls = 0;
    final c = ProfilePhotoController(
      send: (path, onProgress) async {
        calls++;
        onProgress(10, 10);
        await hold.future;
        throw _rejected();
      },
      offline: () async => false,
    );
    Get.put<ProfilePhotoController>(c, permanent: true);
    await _open(t, const ProfilePhotoScreen());
    c.localPath.value = _files(1).single;
    await settle(t);
    await _tap(t, find.text('Continue'));
    expect(find.byType(PhotoWaitOverlay), findsOneWidget);
    await _shot(t, 'profile_gate_loading');
    hold.complete();
    await settle(t);
    expect(find.byType(PhotoWaitOverlay), findsNothing);
    expect(find.text(PhotoCheck.rejected), findsOneWidget);
    expect(c.refused.value, isTrue);
    expect(c.failed.value, isFalse);
    expect(c.localPath.value, isNotNull);
    await _shot(t, 'profile_gate_rejected');
    await _tap(t, find.text('Continue'));
    expect(calls, 1);
    await drain(t);
  });

  testWidgets('changing the picture from a tab: the wait covers the app and a refusal is only said', (t) async {
    Get.testMode = false;
    final hold = Completer<void>();
    final c = ProfilePhotoController(
      send: (path, onProgress) async {
        await hold.future;
        throw _rejected();
      },
      offline: () async => false,
    );
    await t.pumpWidget(const SizedBox.shrink());
    await pumpPhone(t, const RepaintBoundary(key: _shotKey, child: Scaffold(body: Center(child: Text('PROFILE')))), toastHost: true);
    c.localPath.value = _files(1).single;
    c.failed.value = true;
    final done = c.retryChange();
    await settle(t);
    expect(find.byType(PhotoWaitOverlay), findsOneWidget);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(PhotoWaitOverlay), findsOneWidget);
    await _shot(t, 'profile_change_loading');
    hold.complete();
    await done;
    await settle(t);
    expect(find.byType(PhotoWaitOverlay), findsNothing);
    expect(find.text(PhotoCheck.rejected), findsOneWidget);
    expect(c.localPath.value, isNull);
    expect(c.failed.value, isFalse);
    await drain(t);
  });

  test('refused names follow the files that were sent, also after Make main', () async {
    Get.reset();
    putSeeker();
    final send = _Send()..error = _rejected(['new1']);
    final c = send.controller(stored: const [PhotoItem(id: 'a'), PhotoItem(id: 'b')]);
    await c.load();
    final file = _files(1).single;
    c.add([file]);
    c.makeMain(2);
    expect(await c.save(), isFalse);
    expect(c.refused, {file});
    expect(c.failed.value, isFalse);
    expect(await c.save(), isFalse);
    expect(send.plans, hasLength(1), reason: 'a refused photo is not sent again');
    c.removeAt(0);
    expect(c.hasRefused, isFalse);
  });

  test('a refusal that names no photo marks every new one', () async {
    Get.reset();
    putSeeker();
    final send = _Send()..error = _rejected();
    final c = send.controller();
    await c.load();
    final files = _files(2);
    c.add(files);
    await c.save();
    expect(c.refused, files.toSet());
  });

  test('the check not running keeps Try again and shows its own line', () async {
    Get.reset();
    putSeeker();
    final send = _Send()..error = _refusal(503, 'PhotoCheckUnavailable', 'x');
    final c = send.controller();
    await c.load();
    c.add(_files(2));
    expect(await c.save(), isFalse);
    expect(c.failed.value, isTrue);
    expect(c.hasRefused, isFalse);
    expect(c.failureLine, PhotoCheck.unavailable);
    expect(ErrorMessages.messageFor(_rejected()), PhotoCheck.rejected);
  });

  test('photo uploads wait longer than the server check; other calls keep 15 s', () async {
    Get.reset();
    putSeeker();
    final server = installServer();
    server.on('PUT', '/users/me/photos', null);
    server.on('PUT', '/users/me/photo', null);
    final set = UserPhotosController();
    set.add(_files(2));
    await set.save();
    expect(server.calls('PUT', '/users/me/photos').single.receiveTimeout, PhotoCheck.photoSetTimeout(2));
    expect(server.calls('PUT', '/users/me/photos').single.sendTimeout, PhotoCheck.photoSetTimeout(2));
    final one = ProfilePhotoController(offline: () async => false)..localPath.value = _files(1).single;
    await one.upload();
    expect(server.calls('PUT', '/users/me/photo').single.receiveTimeout, PhotoCheck.onePhotoTimeout);
    expect(server.calls('PUT', '/users/me/photo').single.sendTimeout, PhotoCheck.onePhotoTimeout);
    server.on('POST', '/stays/me/photos', null);
    await ApiService.postFormData('/stays/me/photos', FormData(), receiveTimeout: PhotoCheck.onePhotoTimeout);
    expect(server.calls('POST', '/stays/me/photos').single.sendTimeout, PhotoCheck.onePhotoTimeout);
    expect(ApiService.dio.options.receiveTimeout, const Duration(seconds: 15));
    expect(Get.find<AuthController>(), isNotNull);
  });
}
