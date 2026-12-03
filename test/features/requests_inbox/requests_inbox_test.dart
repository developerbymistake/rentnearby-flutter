import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/config/notification_inbox_strings.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/notification_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/notices/notice_copy.dart';
import 'package:bakhli/features/buddy/notices/notice_strings.dart';
import 'package:bakhli/features/friends/data/friends_api.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/features/outings/models/outing_inbox_models.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/features/outings/outing_strings.dart';
import 'package:bakhli/features/outings/requests/outing_limit_prompt.dart';
import 'package:bakhli/features/requests_inbox/requests_inbox_controller.dart';
import 'package:bakhli/features/requests_inbox/requests_inbox_view.dart';
import 'package:bakhli/models/notification_model.dart';
import 'package:bakhli/repositories/notification_repository.dart';
import 'package:bakhli/screens/notifications_screen.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/five_sizes.dart';
import '../outings/requests/requests_test_kit.dart';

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
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}
}

Map<String, dynamic> inboxPage(List<Map<String, dynamic>> rows) => envelope({'items': rows, 'nextCursor': null});

Map<String, dynamic> friendRow(String id, String name, int age) => {...sample('request_inbox_row_friend.json'), 'id': id, 'person': person('u-$id', name, age: age)};

Map<String, dynamic> joinRow(String id, String name, int age, String title) =>
    {...sample('request_inbox_row_join.json'), 'id': id, 'person': person('u-$id', name, age: age), 'tripId': tripId, 'tripTitle': title};

// Goldens must not move with the wall clock: notice rows are always "Just now" today.
String _justNow() => DateTime.now().toUtc().subtract(const Duration(seconds: 20)).toIso8601String();

final mockRows = [friendRow('f1', 'Aman', 26), joinRow('j1', 'Riya', 24, 'Nainital trip')];

void main() {
  late RequestsKit kit;

  setUp(() {
    kit = RequestsKit();
    kit.catchPrompts();
    FriendsApi.instance = FriendsApi(transport: kit.t, reads: kit.reads);
  });

  tearDown(() {
    OutingLimitPrompt.debugReset();
    FriendsApi.instance = FriendsApi();
    Get.reset();
  });

  RequestsInboxController controller() => RequestsInboxController(join: kit.join, reads: kit.reads, friends: FriendsApi(transport: kit.t, reads: kit.reads));

  group('controller', () {
    test('nothing loads until the tab starts it', () async {
      final c = controller();
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(mockRows));
      expect(kit.t.calls, isEmpty);
      c.start();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.state.value, InboxLoad.ready);
      expect(c.visible.length, 2);
    });

    test('friend accept calls the friend route, join decline the join route; rows leave', () async {
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(mockRows));
      kit.t.when('POST', OutingPaths.acceptFriend('f1'), (_) => envelope({'friend': person('u-f1', 'Aman')}));
      kit.t.when('POST', OutingPaths.declineJoin('j1'), (_) => envelope(null));
      final c = controller();
      await c.load();
      expect(await c.answer(c.rows.first, accept: true), isNull);
      expect(await c.answer(c.rows.first, accept: false), isNull);
      expect(c.rows, isEmpty);
      expect(kit.callsTo('POST', OutingPaths.acceptFriend('f1')).length, 1);
      expect(kit.callsTo('POST', OutingPaths.declineJoin('j1')).length, 1);
    });

    test('invite rows answer through the invite routes', () async {
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage([sample('request_inbox_row_invite.json')]));
      kit.t.when('POST', OutingPaths.acceptInvite('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee'), (_) => envelope(null));
      final c = controller();
      await c.load();
      expect(await c.answer(c.rows.single, accept: true), isNull);
      expect(kit.callsTo('POST', OutingPaths.acceptInvite('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee')).length, 1);
    });

    test('a refusal brings the row back (ER4)', () async {
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(mockRows));
      kit.t.when('POST', OutingPaths.acceptJoin('j1'), (c) => throw refusal(c.path, 409, 'TripFull'));
      final c = controller();
      await c.load();
      final f = await c.answer(c.rows.last, accept: true);
      expect(f, isNotNull);
      expect(c.visible.map((r) => r.id), ['f1', 'j1']);
    });
  });

  group('N1b / N1c view', () {
    Widget view(RequestsInboxController c) => Scaffold(body: RequestsInboxView(controller: c));

    testWidgets('N1b: friend and join rows with Decline and Accept', (t) async {
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(mockRows));
      await pumpRequests(t, view(controller()));
      expect(find.text('Aman'), findsOneWidget);
      expect(find.text(NoticeStrings.friendRequestKind), findsOneWidget);
      expect(find.text(NoticeStrings.wantsToJoin('Nainital trip')), findsOneWidget);
      expect(find.text(OutingStrings.accept), findsNWidgets(2));
      expect(find.text(OutingStrings.decline), findsNWidgets(2));
    });

    testWidgets('N1c: empty list shows one short line, no art', (t) async {
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(const []));
      await pumpRequests(t, view(controller()));
      expect(find.byKey(RequestsInboxView.emptyKey), findsOneWidget);
      expect(find.text(NotificationInboxStrings.emptyRequests), findsOneWidget);
      expect(find.byType(Text), findsOneWidget);
      expect(find.byType(Art3D), findsNothing);
    });

    testWidgets('inline accept removes the row at once', (t) async {
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(mockRows));
      kit.t.when('POST', OutingPaths.acceptJoin('j1'), (_) => envelope(null));
      await pumpRequests(t, view(controller()));
      await t.tap(find.byKey(RequestsInboxView.acceptKey('j1')));
      await pumpToast(t, const Duration(milliseconds: 400));
      expect(find.text('Riya'), findsNothing);
      await drainToasts(t);
    });

    testWidgets('load error: Retry', (t) async {
      kit.t.when('GET', OutingPaths.inbox, (c) => throw refusal(c.path, 500, 'Boom'));
      await pumpRequests(t, view(controller()));
      expect(find.text(OutingStrings.retry), findsOneWidget);
    });

    testSevenSizes('N1b rows', () {
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(mockRows));
      return view(controller());
    });
  });

  group('notice rows', () {
    test('a hidden outing says "a plan" and opens nothing', () {
      final v = NoticeCopy.ofRow(NoticeRow.fromJson(sample('notice_row_not_visible.json')))!;
      expect(v.title, NoticeStrings.removedRow('a plan'));
    });

    test('JoinAccepted opens the page', () {
      final v = NoticeCopy.ofRow(NoticeRow.fromJson(sample('notice_row.json')))!;
      expect(v.title, NoticeStrings.joinAcceptedRow('Nainital with friends'));
      expect(v.route, OutingRouteNames.page);
      expect(v.args['tripId'], 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    });

    test('FriendRequest names the first name only and opens Friend requests', () {
      final v = NoticeCopy.ofRow(NoticeRow.fromJson({...sample('notice_row.json'), 'kind': 'FriendRequest'}))!;
      expect(v.title, NoticeStrings.friendRequestRow('Aman'));
      expect(v.route, OutingRouteNames.friendRequests);
    });

    test('a cancelled event opens My Events; without a kind the route has no args', () {
      final row = {...sample('notice_row_not_visible.json'), 'kind': 'PlanDeleted'};
      final v = NoticeCopy.ofRow(NoticeRow.fromJson({...row, 'tripKind': 'event'}))!;
      expect(v.route, OutingRouteNames.myOutings);
      expect(v.args, {OutingRouteArgs.kind: 'event'});
      expect(NoticeCopy.ofRow(NoticeRow.fromJson(row))!.args, isEmpty);
    });
  });

  group('N1 notifications chips', () {
    // The tap frame starts the 200 ms KitChoiceChip animation; the extra pumps run it to its end.
    Future<void> pickChip(WidgetTester t, String label) async {
      await t.tap(find.text(label));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    }

    Future<void> open(WidgetTester t, {Size size = const Size(392, 800), double scale = 1.0}) async {
      Get.testMode = true;
      Get.put<NotificationRepository>(_Repo());
      Get.put(NotificationController());
      Get.put<AuthController>(_Auth());
      Get.put<NotificationService>(_Svc());
      kit.t.when('GET', OutingPaths.notices, (c) => envelope({
            'items': [
              if (c.params?['tab'] == 'all') {...sample('notice_row.json'), 'createdAt': _justNow()},
              if (c.params?['tab'] == 'plans') {...sample('notice_row_not_visible.json'), 'createdAt': _justNow()},
            ],
            'nextCursor': null,
          }));
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(mockRows));
      await pumpRequests(t, const NotificationsScreen(), size: size, textScale: scale, pages: [GetPage<dynamic>(name: AppRoutes.notifications, page: () => const NotificationsScreen())]);
    }

    testWidgets('a picked chip ends its 200 ms animation selected: the Requests chip is the blue one', (t) async {
      await open(t);
      await pickChip(t, NoticeStrings.chipRequests);
      final requests = t.widget<KitChoiceChip>(find.ancestor(of: find.text(NoticeStrings.chipRequests), matching: find.byType(KitChoiceChip)));
      final all = t.widget<KitChoiceChip>(find.ancestor(of: find.text(NoticeStrings.chipAll), matching: find.byType(KitChoiceChip)));
      expect(requests.selected, isTrue);
      expect(all.selected, isFalse);
    });

    testWidgets('All / Requests / Plans & Events; each tab loads on first show', (t) async {
      await open(t);
      expect(find.text(NoticeStrings.chipAll), findsOneWidget);
      expect(find.text(NoticeStrings.chipRequests), findsOneWidget);
      expect(find.text(NoticeStrings.chipPlans), findsOneWidget);
      expect(find.text(NoticeStrings.joinAcceptedRow('Nainital with friends')), findsOneWidget);
      expect(kit.callsTo('GET', OutingPaths.inbox), isEmpty);
      await t.tap(find.text(NoticeStrings.chipRequests));
      await t.pump(const Duration(milliseconds: 400));
      expect(kit.callsTo('GET', OutingPaths.inbox).length, 1);
      expect(find.text('Aman'), findsOneWidget);
      await t.tap(find.text(NoticeStrings.chipPlans));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text(NoticeStrings.removedRow('a plan')), findsOneWidget);
    });

    testWidgets('chips fit at 320 wide and text 1.3 (they scroll sideways)', (t) async {
      await open(t, size: const Size(320, 568), scale: 1.3);
      expect(t.takeException(), isNull);
    });

    testWidgets('frame N1 golden', (t) async {
      await open(t);
      await expectLater(find.byType(NotificationsScreen), matchesGoldenFile(golden('N1')));
    });

    testWidgets('frame N1b golden', (t) async {
      await open(t);
      await pickChip(t, NoticeStrings.chipRequests);
      await expectLater(find.byType(NotificationsScreen), matchesGoldenFile(golden('N1b')));
    });

    testWidgets('frame N1c golden', (t) async {
      await open(t);
      kit.t.when('GET', OutingPaths.inbox, (_) => inboxPage(const []));
      await pickChip(t, NoticeStrings.chipRequests);
      await expectLater(find.byType(NotificationsScreen), matchesGoldenFile(golden('N1c')));
    });
  });

  test('the theme used by the screen exists', () => expect(AppTheme.theme, isNotNull));
}
