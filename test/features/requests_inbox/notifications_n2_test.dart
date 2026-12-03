import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/notification_inbox_strings.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/notification_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/notices/notice_strings.dart';
import 'package:bakhli/features/buddy/notices/widgets/inbox_flat_row.dart';
import 'package:bakhli/features/friends/data/friends_api.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/social/shared/social_strings.dart';
import 'package:bakhli/models/notification_model.dart';
import 'package:bakhli/repositories/notification_repository.dart';
import 'package:bakhli/screens/notifications_screen.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../outings/requests/requests_test_kit.dart';

class _Repo extends NotificationRepository {
  _Repo({this.fail = false, this.unread = 2});

  final bool fail;
  int unread;
  final cleared = <String>[];
  var markedAll = 0;
  List<NotificationModel> rows = [
    NotificationModel(id: 'o1', type: 'PlanExpired', title: 'Your plan ended', body: 'Renew to keep your stays live', actionRoute: null, actionArguments: null, isRead: false, createdAt: _startOfToday()),
  ];

  @override
  Future<({List<NotificationModel> items, bool hasMore, String? nextCursor})> getNotifications({String? cursor, int page = 1, int pageSize = 20}) async =>
      (items: rows, hasMore: false, nextCursor: null);

  @override
  Future<int> getUnreadCount() async => unread;

  @override
  Future<void> markRead(String id) async {}

  @override
  Future<void> markAllRead() async => markedAll++;

  @override
  Future<void> clearAll(String tab) async {
    cleared.add(tab);
    if (fail) throw Exception('down');
    if (tab == NoticeClearTab.all) {
      rows = [];
      unread = 0;
    }
  }
}

class _Auth extends GetxController implements AuthController {
  _Auth({this.locked = false});

  final bool locked;

  @override
  bool get roleChangeLocked => locked;

  @override
  bool get canUseTravellerFeatures => true;

  @override
  bool canOpenRoute(String route) => true;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Svc extends NotificationService {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

// Goldens must not move with the wall clock: the old row is always "12:00 AM" today, plan rows "Just now".
DateTime _startOfToday() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

String _justNow() => DateTime.now().toUtc().subtract(const Duration(seconds: 20)).toIso8601String();

Map<String, dynamic> get _planRow => {...sample('notice_row.json'), 'id': 'n-plan', 'read': false, 'createdAt': _justNow()};
Map<String, dynamic> get _plan2 => {...sample('notice_row_not_visible.json'), 'id': 'n-plan2', 'createdAt': _justNow()};

void main() {
  late RequestsKit kit;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    kit = RequestsKit();
    kit.catchPrompts();
    FriendsApi.instance = FriendsApi(transport: kit.t, reads: kit.reads);
  });
  tearDown(Get.reset);

  Future<_Repo> open(WidgetTester t, {_Repo? repo, Size size = const Size(392, 800), double scale = 1.0, bool emptyNotices = false, bool roleLocked = false}) async {
    Get.testMode = true;
    final r = repo ?? _Repo();
    Get.put<NotificationRepository>(r);
    Get.put(NotificationController());
    Get.put<AuthController>(_Auth(locked: roleLocked));
    Get.put<NotificationService>(_Svc());
    kit.t.when('GET', OutingPaths.notices, (c) => envelope({
          'items': emptyNotices ? const [] : [if (c.params?['tab'] == 'all') _planRow, if (c.params?['tab'] == 'plans') _plan2],
          'nextCursor': null,
        }));
    kit.t.when('GET', OutingPaths.inbox, (_) => envelope({'items': const [], 'nextCursor': null}));
    await pumpRequests(t, const NotificationsScreen(), size: size, textScale: scale, pages: [GetPage<dynamic>(name: AppRoutes.notifications, page: () => const NotificationsScreen())]);
    return r;
  }

  Future<void> pickChip(WidgetTester t, String label) async {
    await t.tap(find.text(label));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  final clear = find.byKey(const ValueKey('notifications_clear_all'));
  final confirm = find.byKey(const ValueKey('notifications_clear_confirm'));
  final cancel = find.byKey(const ValueKey('notifications_clear_cancel'));
  final blank = find.byKey(const ValueKey('notifications_blank'));

  Future<void> tapClear(WidgetTester t) async {
    await t.tap(clear);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  group('N2 header and chips', () {
    testWidgets('N2: chips carry an icon each (bell, person-plus, calendar)', (t) async {
      await open(t);
      for (final (label, icon) in [
        (NoticeStrings.chipAll, Icons.notifications_rounded),
        (NoticeStrings.chipRequests, Icons.person_add_alt_1_rounded),
        (NoticeStrings.chipPlans, Icons.calendar_month_rounded),
      ]) {
        final chip = find.ancestor(of: find.text(label), matching: find.byType(KitChoiceChip));
        expect(find.descendant(of: chip, matching: find.byIcon(icon)), findsOneWidget, reason: label);
      }
    });

    testWidgets('N2: Clear All sits at the right edge under the chips while the list has rows', (t) async {
      await open(t);
      expect(clear, findsOneWidget);
      expect(find.text(NotificationInboxStrings.clearAll), findsOneWidget);
      expect(find.byKey(const ValueKey('notifications_settings')), findsOneWidget);
      expect(find.byKey(const ValueKey('notifications_menu')), findsOneWidget);
      expect(t.getRect(clear).top, greaterThanOrEqualTo(t.getRect(find.text(NoticeStrings.chipAll)).bottom));
    });

    testWidgets('N2b: Requests tab hides Clear All and Mark all read', (t) async {
      await open(t);
      await pickChip(t, NoticeStrings.chipRequests);
      expect(clear, findsNothing);
      expect(find.byKey(const ValueKey('notifications_menu')), findsNothing);
    });

    testWidgets('N2g: nothing yet hides Clear All and shows one short line under the header', (t) async {
      final r = _Repo(unread: 0)..rows = [];
      await open(t, repo: r, emptyNotices: true);
      expect(clear, findsNothing);
      expect(find.byKey(const ValueKey('notifications_menu')), findsNothing);
      expect(blank, findsOneWidget);
      expect(find.text(NotificationInboxStrings.empty), findsOneWidget);
      expect(find.byType(StateCard3D), findsNothing, reason: 'one line only, no art or button');
    });

    testWidgets('N2d: Mark all read stays in the three dots menu', (t) async {
      final r = await open(t);
      await t.tap(find.byKey(const ValueKey('notifications_menu')));
      // The menu route's ticker starts on the first frame after the push; one more frame lets it open fully.
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(NotificationInboxStrings.markAllRead), findsOneWidget);
      expect(find.text(NotificationInboxStrings.clearAll), findsOneWidget, reason: 'Clear All is on the page, not in the menu');
      await t.tap(find.text(NotificationInboxStrings.markAllRead));
      await t.pump(const Duration(milliseconds: 400));
      expect(r.markedAll, 1);
    });

    testWidgets('header fits at 320 wide and text 1.3 with Clear All', (t) async {
      await open(t, size: const Size(320, 640), scale: 1.3);
      expect(clear, findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('rejected role request row', () {
    for (final locked in [false, true]) {
      testWidgets('read row has a tap only while the role can change (locked: $locked)', (t) async {
        final r = _Repo(unread: 0)
          ..rows = [
            NotificationModel(id: 'r1', type: 'RoleRequestRejected', title: 'Role request rejected', body: 'Reason', actionRoute: AppRoutes.notifications, actionArguments: null, isRead: true, createdAt: _startOfToday()),
          ];
        await open(t, repo: r, emptyNotices: true, roleLocked: locked);
        final row = t.widget<InboxFlatRow>(find.byType(InboxFlatRow));
        expect(row.onTap, locked ? isNull : isNotNull);
      });
    }
  });

  group('N2h / N2i Clear All', () {
    testWidgets('N2h: confirm dialog with the real strings; Cancel changes nothing', (t) async {
      final r = await open(t);
      await tapClear(t);
      expect(find.text(NotificationInboxStrings.clearAllTitle), findsOneWidget);
      expect(find.text(NotificationInboxStrings.clearAllBody), findsOneWidget);
      expect(confirm, findsOneWidget);
      await t.tap(cancel);
      await t.pump(const Duration(milliseconds: 400));
      expect(r.cleared, isEmpty);
      expect(find.text('Your plan ended'), findsOneWidget);
    });

    testWidgets('N2i: All clears at once, toast, empty line, bell 0, Clear All and dots hide', (t) async {
      final r = await open(t);
      final c = Get.find<NotificationController>();
      expect(c.unreadCount.value, 2);
      await tapClear(t);
      await t.tap(confirm);
      await pumpToast(t, const Duration(milliseconds: 400));
      expect(r.cleared, [NoticeClearTab.all]);
      expect(find.text('Your plan ended'), findsNothing);
      expect(blank, findsOneWidget);
      expect(find.text(NotificationInboxStrings.empty), findsOneWidget);
      expect(find.byType(StateCard3D), findsNothing);
      expect(find.text(NotificationInboxStrings.cleared), findsOneWidget);
      expect(c.unreadCount.value, 0);
      expect(clear, findsNothing);
      expect(find.byKey(const ValueKey('notifications_menu')), findsNothing);
      await drainToasts(t);
    });

    testWidgets('N2i: a failed call brings the rows back with the error toast', (t) async {
      await open(t, repo: _Repo(fail: true));
      await tapClear(t);
      await t.tap(confirm);
      await pumpToast(t, const Duration(milliseconds: 400));
      expect(find.text('Your plan ended'), findsOneWidget);
      expect(find.text(SocialStrings.failed), findsOneWidget);
      expect(Get.find<NotificationController>().unreadCount.value, 2);
      await drainToasts(t);
    });

    testWidgets('N2c: Clear All on Plans & Events clears only that chip', (t) async {
      final r = await open(t);
      await pickChip(t, NoticeStrings.chipPlans);
      expect(clear, findsOneWidget);
      await tapClear(t);
      await t.tap(confirm);
      await pumpToast(t, const Duration(milliseconds: 400));
      expect(r.cleared, [NoticeClearTab.plans]);
      expect(blank, findsOneWidget);
      expect(find.byType(StateCard3D), findsNothing);
      expect(clear, findsNothing);
      await drainToasts(t);
    });
  });

  group('NotificationController.clearAll', () {
    test('all: clears the list and the bell, calls the route with tab=all', () async {
      Get.testMode = true;
      final r = _Repo();
      Get.put<NotificationRepository>(r);
      final c = NotificationController();
      Get.put(c);
      await c.loadNotifications();
      await c.loadUnreadCount();
      var local = 0;
      final ok = await c.clearAll(tab: NoticeClearTab.all, clearLocal: () => local++, restoreLocal: () => fail('no restore'));
      expect(ok, isTrue);
      expect(local, 1);
      expect(c.notifications, isEmpty);
      expect(c.unreadCount.value, 0);
      expect(r.cleared, ['all']);
    });

    test('failure restores the rows, the bell and the local lists', () async {
      Get.testMode = true;
      final r = _Repo(fail: true);
      Get.put<NotificationRepository>(r);
      final c = NotificationController();
      Get.put(c);
      await c.loadNotifications();
      await c.loadUnreadCount();
      var restored = 0;
      final ok = await c.clearAll(tab: NoticeClearTab.all, clearLocal: () {}, restoreLocal: () => restored++);
      expect(ok, isFalse);
      expect(restored, 1);
      expect(c.notifications.map((n) => n.id), ['o1']);
      expect(c.unreadCount.value, 2);
    });

    test('plans: keeps the old rows and reloads the bell from the server', () async {
      Get.testMode = true;
      final r = _Repo(unread: 5);
      Get.put<NotificationRepository>(r);
      final c = NotificationController();
      Get.put(c);
      await c.loadNotifications();
      final ok = await c.clearAll(tab: NoticeClearTab.plans, clearLocal: () {}, restoreLocal: () {});
      await Future<void>.delayed(Duration.zero);
      expect(ok, isTrue);
      expect(c.notifications.map((n) => n.id), ['o1']);
      expect(c.unreadCount.value, 5);
      expect(r.cleared, ['plans']);
    });

    test('All deletes both stores (DELETE /notifications and /notifications/notices?tab=all); Plans only the plan notices', () {
      expect(NotificationRepository.clearPaths(NoticeClearTab.all), ['/notifications', '/notifications/notices?tab=all']);
      expect(NotificationRepository.clearPaths(NoticeClearTab.plans), ['/notifications/notices?tab=plans']);
    });
  });

  group('N2 goldens', () {
    testWidgets('frame N2 golden', (t) async {
      await open(t);
      await precacheArt(t);
      await expectLater(find.byType(NotificationsScreen), matchesGoldenFile(golden('N2')));
    });

    testWidgets('frame N2c golden', (t) async {
      await open(t);
      await pickChip(t, NoticeStrings.chipPlans);
      await precacheArt(t);
      await expectLater(find.byType(NotificationsScreen), matchesGoldenFile(golden('N2c')));
    });

    testWidgets('frame N2h golden', (t) async {
      await open(t);
      await tapClear(t);
      await precacheArt(t);
      await expectLater(find.byType(Dialog3D), matchesGoldenFile(golden('N2h')));
    });

    testWidgets('frame N2g golden', (t) async {
      final r = _Repo(unread: 0)..rows = [];
      await open(t, repo: r, emptyNotices: true);
      await precacheArt(t);
      await expectLater(find.byType(NotificationsScreen), matchesGoldenFile(golden('N2g')));
    });
  });
}
