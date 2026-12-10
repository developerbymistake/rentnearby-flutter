import 'dart:io';

import 'package:bakhli/config/user_photos_strings.dart';
import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/user_photos_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_photos.dart';
import 'package:bakhli/features/social/a/photos/photo_sheets.dart';
import 'package:bakhli/features/social/a/photos/photos_page.dart';
import 'package:bakhli/features/social/a/photos/photos_strings.dart';
import 'package:bakhli/utils/photo_upload/photo_pick_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import '../shared/social_test_support.dart';

List<PhotoItem> _stored(int n) => [
  for (var i = 0; i < n; i++) PhotoItem(id: 'id${i + 1}'),
];

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  late List<List<Map<String, String>>> plans;
  late List<PhotoItem> server;

  setUp(() {
    Get.reset();
    putSeeker();
    plans = [];
    server = _stored(3);
  });
  tearDown(Get.reset);

  UserPhotosController make({bool verified = false}) => UserPhotosController(
    fetch: () async => List.of(server),
    send: (plan, files, onProgress) async {
      plans.add(plan);
      return {
        'data': {
          'id': 'me',
          'phoneNumber': '9897012345',
          'createdAt': '2026-11-22T10:00:00Z',
        },
      };
    },
    verified: () => verified,
  );

  Future<UserPhotosController> openPage(
    WidgetTester t, {
    int stored = 3,
    bool verified = false,
  }) async {
    server = _stored(stored);
    final c = make(verified: verified);
    await pumpSocial(t, PhotosPage(controller: c), size: const Size(392, 900));
    return c;
  }

  Finder close() => find.byKey(PhotoSlot.closeKey);

  testWidgets('3 photos: a red X on every box, Save off, hint line', (t) async {
    await openPage(t);
    expect(find.text(PhotosStrings.pageTitle), findsOneWidget);
    expect(close(), findsNWidgets(3));
    expect(find.text(PhotosStrings.ofThree(3)), findsOneWidget);
    expect(find.text(PhotosStrings.tapHint), findsOneWidget);
    expect(
      t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey)).enabled,
      isFalse,
    );
    await drain(t);
  });

  testWidgets(
    'back with unsaved changes asks first, Keep editing stays on the page',
    (t) async {
      final c = await openPage(t);
      c.removeAt(2);
      await settle(t);
      await t.binding.handlePopRoute();
      await settle(t);
      expect(find.text(PhotosStrings.discardTitle), findsOneWidget);
      await t.tap(find.text(PhotosStrings.discardKeep));
      await settle(t);
      expect(find.text(PhotosStrings.discardTitle), findsNothing);
      expect(find.text(PhotosStrings.pageTitle), findsOneWidget);
      await drain(t);
    },
  );

  testWidgets('exactly 2 photos: no X, Photo 3 empty, the "at least 2" line', (
    t,
  ) async {
    await openPage(t, stored: 2);
    expect(close(), findsNothing);
    expect(find.text(PhotosStrings.tapHint), findsOneWidget);
    expect(find.text(PhotosStrings.slot(2)), findsOneWidget);
    await drain(t);
  });

  testWidgets(
    'tap X at 3 photos removes it, Save turns on, X disappears at 2',
    (t) async {
      final c = await openPage(t);
      await t.tap(close().last);
      await settle(t);
      expect(c.count, 2);
      expect(close(), findsNothing);
      expect(
        t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey)).enabled,
        isTrue,
      );
      await drain(t);
    },
  );

  testWidgets(
    'tap a box: sheet with Change, Make main, Remove; Main has no Make main',
    (t) async {
      await openPage(t);
      final boxes = find.bySemanticsLabel(PhotosStrings.semSlot(1, true));
      await t.tap(boxes.first);
      await settle(t);
      expect(find.byKey(PhotoSheets.changeKey), findsOneWidget);
      expect(find.byKey(PhotoSheets.mainKey), findsOneWidget);
      expect(find.byKey(PhotoSheets.removeKey), findsOneWidget);
      await t.tap(find.text(PhotosStrings.cancel));
      await settle(t);
      await t.tap(find.bySemanticsLabel(PhotosStrings.semSlot(0, true)).first);
      await settle(t);
      expect(find.byKey(PhotoSheets.mainKey), findsNothing);
      await drain(t);
    },
  );

  testWidgets('at 2 photos Remove is greyed with its reason and does nothing', (
    t,
  ) async {
    final c = await openPage(t, stored: 2);
    await t.tap(find.bySemanticsLabel(PhotosStrings.semSlot(1, true)).first);
    await settle(t);
    expect(find.text(PhotosStrings.needTwo), findsWidgets);
    await t.tap(find.byKey(PhotoSheets.removeKey));
    await settle(t);
    expect(c.count, 2);
    expect(find.byKey(PhotoSheets.removeKey), findsOneWidget);
    await drain(t);
  });

  testWidgets(
    'Make main reorders locally and Save sends the final order in one call',
    (t) async {
      final c = await openPage(t);
      await t.tap(find.bySemanticsLabel(PhotosStrings.semSlot(1, true)).first);
      await settle(t);
      await t.tap(find.byKey(PhotoSheets.mainKey));
      await settle(t);
      expect(c.items.map((i) => i.id), ['id2', 'id1', 'id3']);
      await t.tap(find.byKey(OnbBottom.buttonKey));
      await settle(t);
      expect(plans, hasLength(1));
      expect(plans.single, [
        {'id': 'id2'},
        {'id': 'id1'},
        {'id': 'id3'},
      ]);
      expect(find.text(PhotosStrings.saved), findsOneWidget);
      await drain(t);
    },
  );

  testWidgets(
    'verified user: a new photo shows the warning; Keep sends nothing, Change saves',
    (t) async {
      final c = await openPage(t, verified: true);
      final file = File('${Directory.systemTemp.path}/photos_page_warn.jpg')
        ..writeAsBytesSync([1, 2, 3]);
      addTearDown(() => file.existsSync() ? file.deleteSync() : null);
      c.replaceAt(1, file.path);
      await settle(t);
      await t.tap(find.byKey(OnbBottom.buttonKey));
      await settle(t);
      expect(find.text(PhotosStrings.warnTitle), findsOneWidget);
      await t.tap(find.text(PhotosStrings.warnKeep));
      await settle(t);
      expect(plans, isEmpty);
      expect(c.changed, isTrue);
      await t.tap(find.byKey(OnbBottom.buttonKey));
      await settle(t);
      await t.tap(find.text(PhotosStrings.warnChange));
      await settle(t);
      expect(plans, hasLength(1));
      await drain(t);
    },
  );

  testWidgets(
    'a failed save keeps the X (so the bad photo can be removed), shows the line and Try again, and keeps the new photo',
    (t) async {
      server = _stored(3);
      final c = UserPhotosController(
        fetch: () async => List.of(server),
        send: (p, f, o) async => throw Exception('down'),
      );
      await pumpSocial(
        t,
        PhotosPage(controller: c),
        size: const Size(392, 900),
      );
      final file = File('${Directory.systemTemp.path}/photos_page_failed.jpg')
        ..writeAsBytesSync([1, 2, 3]);
      addTearDown(() => file.existsSync() ? file.deleteSync() : null);
      c.replaceAt(1, file.path);
      await settle(t);
      await t.tap(find.byKey(OnbBottom.buttonKey));
      await settle(t);
      expect(c.failed.value, isTrue);
      expect(find.text(UserPhotosStrings.uploadFailed), findsOneWidget);
      expect(find.text(PhotosStrings.tryAgain), findsOneWidget);
      expect(close(), findsWidgets);
      expect(c.items[1].localPath, file.path);
      await drain(t);
    },
  );

  testWidgets(
    'gate: Try again after a failed load reloads and releases the gate when the photos are fine',
    (t) async {
      var calls = 0;
      final c = UserPhotosController(
        fetch: () async {
          if (calls++ == 0) throw Exception('down');
          return _stored(2);
        },
      );
      await pumpSocial(
        t,
        PhotosPage(controller: c, gate: true),
        size: const Size(392, 900),
        pages: [
          GetPage(
            name: AppRoutes.main,
            page: () => const Scaffold(body: Text('main page')),
          ),
        ],
      );
      await settle(t);
      expect(c.loadFailed.value, isTrue);
      await t.tap(find.text(PhotosStrings.tryAgain));
      await settle(t);
      expect(c.loaded.value, isTrue);
      expect(find.text('main page'), findsOneWidget);
      await drain(t);
    },
  );

  testWidgets('verified user adding a third photo is warned', (t) async {
    final c = await openPage(t, stored: 2, verified: true);
    c.add(['x.jpg']);
    await settle(t);
    await t.tap(find.byKey(OnbBottom.buttonKey));
    await settle(t);
    expect(find.text(PhotosStrings.warnTitle), findsOneWidget);
    await t.tap(find.text(PhotosStrings.warnKeep));
    await settle(t);
    expect(plans, isEmpty);
    await drain(t);
  });

  testWidgets(
    'onboarding slots: only Photo 1 is active, Photo 2 and 3 do nothing when tapped',
    (t) async {
      final c = UserPhotosController(fetch: () async => const []);
      await c.load();
      await pumpSocial(
        t,
        OnbShell(body: PhotosBody(controller: c)),
        size: const Size(392, 900),
      );
      expect(find.text(PhotosStrings.added(0)), findsOneWidget);
      await t.tap(find.text(PhotosStrings.slot(1)));
      await settle(t);
      expect(find.text(PhotoPickStrings.sheetTitle), findsNothing);
      await t.tap(find.text(PhotosStrings.slot(0)));
      await settle(t);
      expect(find.text(PhotoPickStrings.sheetTitle), findsOneWidget);
      await drain(t);
    },
  );

  testWidgets(
    'onboarding: filling slots one by one, X shifts the rest up, counter follows',
    (t) async {
      final c = UserPhotosController(fetch: () async => const []);
      await c.load();
      await pumpSocial(
        t,
        OnbShell(body: PhotosBody(controller: c)),
        size: const Size(392, 900),
      );
      c.add(['a.jpg']);
      await settle(t);
      expect(find.text(PhotosStrings.added(1)), findsOneWidget);
      expect(close(), findsOneWidget);
      c.add(['b.jpg', 'c.jpg']);
      await settle(t);
      expect(find.text(PhotosStrings.added(3)), findsOneWidget);
      expect(close(), findsNWidgets(3));
      await t.tap(close().first);
      await settle(t);
      expect(c.items.map((i) => i.localPath), ['b.jpg', 'c.jpg']);
      expect(find.text(PhotosStrings.added(2)), findsOneWidget);
      await drain(t);
    },
  );
}
