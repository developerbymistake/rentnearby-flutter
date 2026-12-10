import 'dart:io';

import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../features/social/shared/social_test_support.dart';

const _user = {
  'id': 'me',
  'phoneNumber': '9897012345',
  'createdAt': '2026-11-22T10:00:00Z',
  'profilePhotoUrl': 'https://x/c.jpg',
};

List<PhotoItem> _stored(int n) => [
  for (var i = 0; i < n; i++)
    PhotoItem(id: 'id${i + 1}', url: 'https://x/${i + 1}.jpg'),
];

class _VerifiedMe extends SocialMeApi {
  const _VerifiedMe();

  @override
  Future<BuddyResult<SocialMe>> me() async =>
      BuddyOk(SocialMe.fromJson(const {'faceStatus': 'Verified'}));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initSocialTestStorage);
  late Directory dir;
  late List<String> temps;
  late List<List<Map<String, String>>> plans;
  late List<Map<String, String>> sent;
  late List<PhotoItem> server;
  Object? sendError;

  setUp(() {
    Get.reset();
    putSeeker();
    dir = Directory.systemTemp.createTempSync('photos_test');
    temps = [
      for (var i = 0; i < 3; i++)
        (File('${dir.path}/n$i.jpg')..writeAsBytesSync([i, 2, 3])).path,
    ];
    plans = [];
    sent = [];
    server = _stored(3);
    sendError = null;
  });
  tearDown(() {
    Get.reset();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  UserPhotosController make({bool verified = false}) => UserPhotosController(
    fetch: () async => List.of(server),
    send: (plan, files, onProgress) async {
      if (sendError != null) throw sendError!;
      plans.add(plan);
      sent.add(files);
      onProgress(5, 10);
      return {'data': _user};
    },
    verified: () => verified,
  );

  Future<UserPhotosController> loaded({bool verified = false}) async {
    final c = make(verified: verified);
    await c.load();
    return c;
  }

  test('load fills the slots, nothing changed, Save off', () async {
    final c = await loaded();
    expect(c.count, 3);
    expect(c.changed, isFalse);
    expect(c.canSave, isFalse);
    expect(c.canRemove, isTrue);
  });

  test(
    'add fills only the free slots in order and drops the extra files',
    () async {
      server = _stored(1);
      final c = await loaded();
      expect(c.add(temps), 2);
      expect(c.items.map((i) => i.localPath), [null, temps[0], temps[1]]);
      expect(File(temps[2]).existsSync(), isFalse);
      expect(c.canSave, isTrue);
    },
  );

  test('the same picture twice is taken once, also after a replace', () async {
    server = _stored(0);
    final c = await loaded();
    final copy = (File(
      '${dir.path}/copy.jpg',
    )..writeAsBytesSync([0, 2, 3])).path;
    final r = await c.screen([temps[0], copy]);
    expect(r.keep, [temps[0]]);
    expect(r.duplicate, isTrue);
    expect(c.add(r.keep), 1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(File(copy).existsSync(), isFalse);
    c.add([temps[1]]);
    final copy2 = (File(
      '${dir.path}/copy2.jpg',
    )..writeAsBytesSync([0, 2, 3])).path;
    expect((await c.screen([copy2], except: 1)).duplicate, isTrue);
    expect((await c.screen([copy2], except: 0)).duplicate, isFalse);
    expect(c.items[1].localPath, temps[1]);
    expect(File(temps[0]).existsSync(), isTrue);
  });

  test(
    'removing Main shifts the others up; remove is off at 2 on the page rule',
    () async {
      final c = await loaded();
      c.removeAt(0);
      expect(c.items.map((i) => i.id), ['id2', 'id3']);
      expect(c.canRemove, isFalse);
      expect(c.canSave, isTrue);
    },
  );

  test('fewer than 2 can never be saved', () async {
    final c = await loaded();
    c.removeAt(0);
    c.removeAt(0);
    expect(c.ready, isFalse);
    expect(c.canSave, isFalse);
    expect(await c.save(), isFalse);
    expect(plans, isEmpty);
  });

  test('make main moves the photo to the front', () async {
    final c = await loaded();
    c.makeMain(2);
    expect(c.items.map((i) => i.id), ['id3', 'id1', 'id2']);
    c.makeMain(0);
    expect(c.items.first.id, 'id3');
  });

  test('replace keeps the slot, marks it new, and names it', () async {
    final c = await loaded();
    c.replaceAt(1, temps[0]);
    expect(c.replacedSlot, 1);
    expect(c.items[1].isNew, isTrue);
    c.replaceAt(2, temps[1]);
    expect(c.replacedSlot, isNull);
  });

  group('warning for a verified user', () {
    test('a new picture warns: replaced or added', () async {
      for (final act in <void Function(UserPhotosController)>[
        (c) => c.replaceAt(2, temps[0]),
        (c) => c.replaceAt(0, temps[0]),
      ]) {
        final c = await loaded(verified: true);
        act(c);
        expect(c.needsWarning, isTrue);
      }
      server = _stored(2);
      final c = await loaded(verified: true);
      c.add([temps[0]]);
      expect(c.needsWarning, isTrue);
    });

    test('a new main order or a removal keeps the tick: no warning', () async {
      for (final act in <void Function(UserPhotosController)>[
        (c) => c.makeMain(1),
        (c) => c.removeAt(2),
      ]) {
        final c = await loaded(verified: true);
        act(c);
        expect(c.changed, isTrue);
        expect(c.needsWarning, isFalse);
      }
    });

    test('a user who is not verified is never warned', () async {
      final c = await loaded();
      c.makeMain(1);
      expect(c.needsWarning, isFalse);
    });
  });

  test(
    'save sends the final ordered plan: stored ids and new1..newN, one call',
    () async {
      final c = await loaded();
      c.makeMain(1);
      c.replaceAt(2, temps[0]);
      server = [
        const PhotoItem(id: 'id2', url: 'u2'),
        const PhotoItem(id: 'id1', url: 'u1'),
        const PhotoItem(id: 'n', url: 'un'),
      ];
      expect(await c.save(), isTrue);
      expect(plans, hasLength(1));
      expect(plans.single, [
        {'id': 'id2'},
        {'id': 'id1'},
        {'new': 'new1'},
      ]);
      expect(sent.single, {'new1': temps[0]});
      expect(c.items.map((i) => i.id), ['id2', 'id1', 'n']);
      expect(c.changed, isFalse);
      expect(c.busy.value, isFalse);
    },
  );

  test('nothing changed: save succeeds without a call', () async {
    final c = await loaded();
    expect(await c.save(), isTrue);
    expect(plans, isEmpty);
  });

  test(
    'a failed save keeps every slot and the new file, then Try again sends again',
    () async {
      final c = await loaded();
      c.replaceAt(0, temps[0]);
      sendError = Exception('down');
      expect(await c.save(), isFalse);
      expect(c.failed.value, isTrue);
      expect(c.items.first.localPath, temps[0]);
      expect(File(temps[0]).existsSync(), isTrue);
      sendError = null;
      expect(await c.save(), isTrue);
      expect(c.failed.value, isFalse);
      expect(plans, hasLength(1));
    },
  );

  test('a plan the server no longer knows reloads the stored photos', () async {
    final c = await loaded();
    c.replaceAt(0, temps[0]);
    server = _stored(2);
    sendError = const AppError(
      kind: ErrorKind.refused,
      status: 400,
      type: 'PhotoPlanInvalid',
    );
    expect(await c.save(), isFalse);
    expect(c.items.map((i) => i.id), ['id1', 'id2']);
    expect(c.changed, isFalse);
  });

  test(
    'a failed re-read after a good save leaves nothing unsaved and offers a fresh read',
    () async {
      var reads = 0;
      final d = UserPhotosController(
        fetch: () async {
          if (reads++ == 0) return _stored(3);
          throw Exception('offline');
        },
        send: (plan, files, onProgress) async => {'data': _user},
      );
      await d.load();
      d.replaceAt(0, temps[1]);
      expect(await d.save(), isTrue);
      expect(d.busy.value, isFalse);
      expect(d.changed, isFalse);
      expect(d.loaded.value, isFalse);
      expect(d.loadFailed.value, isTrue);
    },
  );

  test(
    'without a callback the warning follows the real verified flag of /social/me',
    () async {
      final unverified = UserPhotosController(fetch: () async => _stored(3));
      await unverified.load();
      unverified.replaceAt(0, temps[0]);
      expect(unverified.needsWarning, isFalse);
      final me = Get.put(SocialMeController(api: const _VerifiedMe()));
      await me.load();
      final c = UserPhotosController(fetch: () async => _stored(3));
      await c.load();
      c.replaceAt(0, temps[0]);
      expect(c.needsWarning, isTrue);
    },
  );

  test('a load error leaves loaded false with loadFailed set', () async {
    final c = UserPhotosController(fetch: () async => throw Exception('x'));
    await c.load();
    expect(c.loaded.value, isFalse);
    expect(c.loadFailed.value, isTrue);
  });
}
