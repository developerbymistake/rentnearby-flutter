import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/notification_controller.dart';
import 'package:bakhli/features/buddy/notices/notice_strings.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/models/notification_model.dart';
import 'package:bakhli/repositories/notification_repository.dart';
import 'package:bakhli/screens/notifications_screen.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../outings/requests/requests_test_kit.dart';

class _Repo extends NotificationRepository {
  @override
  Future<({List<NotificationModel> items, bool hasMore, String? nextCursor})> getNotifications({String? cursor, int page = 1, int pageSize = 20}) async =>
      (items: const <NotificationModel>[], hasMore: false, nextCursor: null);

  @override
  Future<int> getUnreadCount() async => 0;

  @override
  Future<void> markRead(String id) async {}

  @override
  Future<void> markAllRead() async {}
}

class _Auth extends GetxController implements AuthController {
  @override
  bool get canUseTravellerFeatures => true;

  @override
  bool canOpenRoute(String route) => true;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Svc extends NotificationService {
  final opened = <String>[];

  @override
  // ignore: must_call_super
  Future<void> onInit() async {}

  @override
  void openActionRoute(String pushRoute, Map<String, dynamic>? pushArgs) => opened.add('$pushRoute ${pushArgs ?? const {}}');
}

Map<String, dynamic> _n(String id, String kind, {int? count, String? tripId, String? tripTitle}) => {
      'id': id,
      'kind': kind,
      'count': ?count,
      'tripId': ?tripId,
      'tripTitle': ?tripTitle,
      'createdAt': DateTime.now().toUtc().subtract(const Duration(seconds: 20)).toIso8601String(),
      'read': false,
    };

final _rows = [
  _n('v', 'ProfileViewsDaily', count: 3),
  _n('f', 'FriendReqWaiting', count: 2),
  _n('s', 'JoinSeatsFull', tripId: 't1', tripTitle: 'Nainital trip with the whole college group'),
  _n('z', 'SomethingNew'),
];

void main() {
  late RequestsKit kit;
  late _Svc svc;

  setUp(() {
    kit = RequestsKit();
    kit.catchPrompts();
  });
  tearDown(Get.reset);

  Future<void> open(WidgetTester t, List<Map<String, dynamic>> rows, {Size size = const Size(360, 800), double scale = 1.0}) async {
    kit.t.when('GET', OutingPaths.notices, (_) => envelope({'items': rows, 'nextCursor': null}));
    Get.testMode = true;
    Get.put<NotificationRepository>(_Repo());
    Get.put(NotificationController());
    Get.put<AuthController>(_Auth());
    svc = _Svc();
    Get.put<NotificationService>(svc);
    await pumpRequests(t, const NotificationsScreen(), size: size, textScale: scale);
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('three nudge rows draw and each tap opens its page', (t) async {
    await open(t, _rows);
    expect(find.textContaining(NoticeStrings.profileViewsTitle, findRichText: true), findsOneWidget);
    expect(find.textContaining(NoticeStrings.profileViewsBody(3), findRichText: true), findsOneWidget);
    for (final title in [NoticeStrings.profileViewsTitle, NoticeStrings.friendsWaitingTitle, NoticeStrings.seatsFullTitle]) {
      await t.tap(find.textContaining(title, findRichText: true));
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(svc.opened, [
      '${OutingRouteNames.profileViews} {}',
      '${OutingRouteNames.friendRequests} {tab: received}',
      '${OutingRouteNames.page} {tripId: t1}',
    ]);
    expect(t.takeException(), isNull);
  });

  testWidgets('count rows still draw after a tap and Mark all read', (t) async {
    await open(t, _rows);
    await t.tap(find.textContaining(NoticeStrings.profileViewsTitle, findRichText: true));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const ValueKey('notifications_menu')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('notifications_mark_all')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('notifications_menu')), findsNothing);
    for (final title in [NoticeStrings.profileViewsTitle, NoticeStrings.friendsWaitingTitle, NoticeStrings.seatsFullTitle]) {
      expect(find.textContaining(title, findRichText: true), findsOneWidget, reason: title);
    }
  });

  testWidgets('only unknown kinds: the empty state, no day header', (t) async {
    await open(t, [_n('z', 'SomethingNew')]);
    expect(find.byKey(const ValueKey('notifications_blank')), findsOneWidget);
    expect(find.byKey(const ValueKey('notifications_clear_all')), findsNothing);
    expect(find.text('Today'), findsNothing);
  });

  testWidgets('nudge rows at 320 and text 1.3 do not overflow', (t) async {
    await open(t, _rows, size: const Size(320, 700), scale: 1.3);
    expect(t.takeException(), isNull);
  });
}
