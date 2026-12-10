import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/profile_photo_controller.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_photos.dart';
import 'package:bakhli/screens/profile_photo_screen.dart';
import 'package:bakhli/utils/photo_upload/photo_face_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/real_phone.dart';
import '../social/shared/social_test_support.dart';

Directory? _tmp;
var _seq = 0;

Future<String> _png(int width, int height) async {
  _tmp ??= Directory.systemTemp.createTempSync('face_check');
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()), ui.Paint()..color = const Color(0xFF86EFAC));
  final image = await recorder.endRecording().toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return (File('${_tmp!.path}/f${_seq++}.png')..writeAsBytesSync(data!.buffer.asUint8List())).path;
}

List<String> _files(int n) {
  _tmp ??= Directory.systemTemp.createTempSync('face_check');
  return [for (var i = 0; i < n; i++) (File('${_tmp!.path}/n${_seq++}.jpg')..writeAsBytesSync([1, 2, _seq])).path];
}

void main() {
  final shipped = PhotoFaceCheck.counter;
  setUpAll(initSocialTestStorage);
  tearDown(() => PhotoFaceCheck.counter = shipped);

  testWidgets('a face lets the photo through; none on a large picture is a no-face after one look', (t) async {
    await t.runAsync(() async {
      final path = await _png(1280, 960);
      var looks = 0;
      PhotoFaceCheck.counter = (_) async {
        looks++;
        return 1;
      };
      expect(await PhotoFaceCheck.lacksFace(path), isFalse);
      PhotoFaceCheck.counter = (_) async {
        looks++;
        return 0;
      };
      expect(await PhotoFaceCheck.lacksFace(path), isTrue);
      expect(looks, 2);
    });
  });

  testWidgets('a small picture is looked at again enlarged to a short side of 480, and the copy is removed', (t) async {
    await t.runAsync(() async {
      final path = await _png(240, 320);
      final seen = <String>[];
      var width = 0, height = 0;
      PhotoFaceCheck.counter = (p) async {
        seen.add(p);
        if (p == path) return 0;
        final codec = await ui.instantiateImageCodec(File(p).readAsBytesSync());
        final image = (await codec.getNextFrame()).image;
        width = image.width;
        height = image.height;
        return 1;
      };
      expect(await PhotoFaceCheck.lacksFace(path), isFalse);
      expect([width, height], [480, 640]);
      expect(File(seen.last).existsSync(), isFalse);
    });
  });

  testWidgets('a detector that fails does not block the photo', (t) async {
    await t.runAsync(() async {
      final path = await _png(600, 600);
      PhotoFaceCheck.counter = (_) async => throw Exception('no ML Kit');
      expect(await PhotoFaceCheck.lacksFace(path), isFalse);
      // The shipped detector has no plugin here: the same rule.
      PhotoFaceCheck.counter = shipped;
      expect(await PhotoFaceCheck.lacksFace(path), isFalse);
      // An unreadable file cannot be enlarged: the same rule.
      PhotoFaceCheck.counter = (_) async => 0;
      expect(await PhotoFaceCheck.lacksFace(_files(1).single), isFalse);
    });
  });

  group('photo set', () {
    setUp(() {
      Get.reset();
      putSeeker();
    });

    test('a photo without a face is marked, blocks the upload and is never sent', () async {
      var sends = 0;
      final files = _files(3);
      final c = UserPhotosController(
        fetch: () async => const [],
        send: (plan, f, p) async {
          sends++;
          return {'data': null};
        },
        lacksFace: (p) async => p == files[1],
      );
      await c.load();
      final r = await c.screen(files.sublist(0, 2));
      c.add(r.keep);
      expect(c.problemOf(c.items[1]), PhotoFaceCheck.missing);
      expect(c.problemOf(c.items[0]), isNull);
      expect(c.canSave, isFalse);
      expect(await c.save(), isFalse);
      expect(sends, 0);
      c.removeAt(1);
      c.add((await c.screen([files[2]])).keep);
      expect(c.canSave, isTrue);
    });

    test('a finished look does not release Upload while another is still running', () async {
      final files = _files(2);
      final slow = Completer<bool>();
      final asked = Completer<void>();
      final c = UserPhotosController(
        fetch: () async => const [],
        lacksFace: (p) {
          if (p != files[0]) return Future.value(false);
          asked.complete();
          return slow.future;
        },
      );
      await c.load();
      c.add(_files(2));
      final first = c.screen([files[0]]);
      await asked.future;
      await c.screen([files[1]]);
      expect(c.checking.value, isTrue);
      expect(c.canSave, isFalse);
      slow.complete(false);
      await first;
      expect(c.checking.value, isFalse);
      expect(c.canSave, isTrue);
    });

    test('Upload waits while the faces are being looked for', () async {
      final hold = Completer<bool>();
      final asked = Completer<void>();
      final c = UserPhotosController(
        fetch: () async => const [],
        lacksFace: (_) {
          asked.complete();
          return hold.future;
        },
      );
      await c.load();
      c.add(_files(2));
      final looking = c.screen(_files(1));
      await asked.future;
      expect(c.canSave, isFalse);
      hold.complete(false);
      await looking;
      expect(c.canSave, isTrue);
    });
  });

  group('single photo', () {
    ProfilePhotoController controller(String file, void Function() sent) {
      late final ProfilePhotoController c;
      c = ProfilePhotoController(
        pick: (_) async {
          await c.lookAtOriginal(file);
          return File(file);
        },
        send: (path, onProgress) async {
          sent();
          return {'data': null};
        },
        offline: () async => false,
        lacksFace: (_) async => true,
      );
      return c;
    }

    testWidgets('a traveller sees the reason in the photo slot and nothing is uploaded', (t) async {
      DS.applyApproved();
      addTearDown(DS.debugReset);
      Get.reset();
      putSeeker();
      installServer();
      var sends = 0;
      final file = _files(1).single;
      final c = controller(file, () => sends++);
      Get.put<ProfilePhotoController>(c, permanent: true);
      await pumpPhone(t, const ProfilePhotoScreen(), size: const Size(360, 800), toastHost: true);
      await settle(t);
      await t.runAsync(() => c.choose(t.element(find.byType(ProfilePhotoScreen))));
      await settle(t);
      expect(c.refused.value, isTrue);
      expect(find.text(PhotoFaceCheck.missing), findsOneWidget);
      shotsDir = 'build/photo_screens';
      await shot(t, 'profile_gate_no_face');
      await t.tap(find.text('Continue'));
      await settle(t);
      expect(sends, 0);
      await drain(t);
    });

    test('an owner picture needs no face', () async {
      Get.reset();
      putSeeker();
      Get.find<AuthController>().roleKey.value = UserRoleKeys.stayOwner;
      var looked = false;
      final c = ProfilePhotoController(lacksFace: (_) async => looked = true);
      expect(await c.lookAtOriginal('x.jpg'), isFalse);
      expect(looked, isFalse);
    });
  });

  for (final (name, size, scale) in const [('360', Size(360, 800), 1.0), ('320_big_text', Size(320, 640), 1.3)]) {
    testWidgets('no-face slot renders at $name', (t) async {
      DS.applyApproved();
      addTearDown(DS.debugReset);
      Get.reset();
      putSeeker();
      PhotosBody.imageOverride = (_) => const ColoredBox(color: Color(0xFF86EFAC));
      addTearDown(() => PhotosBody.imageOverride = null);
      final files = _files(3);
      final c = UserPhotosController(fetch: () async => const [], lacksFace: (p) async => p != files[0]);
      await pumpPhone(t, Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: PhotosBody(controller: c)))), size: size, textScale: scale);
      await t.runAsync(() async {
        await c.load();
        c.add((await c.screen(files)).keep);
      });
      await settle(t);
      expect(find.byKey(PhotoSlot.refusedKey), findsNWidgets(2));
      expect(t.takeException(), isNull);
      shotsDir = 'build/photo_screens';
      await shot(t, 'slots_no_face_$name');
    });
  }
}
