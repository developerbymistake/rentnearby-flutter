import 'package:bakhli/config/app_theme.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/notification_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:bakhli/models/notification_model.dart';
import 'package:bakhli/repositories/notification_repository.dart';
import 'package:bakhli/screens/notifications_screen.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../features/outings/requests/requests_test_kit.dart';

class _Repo extends NotificationRepository {
  @override
  Future<({List<NotificationModel> items, bool hasMore, String? nextCursor})> getNotifications({String? cursor, int page = 1, int pageSize = 20}) async => (
        items: List.generate(
          12,
          (i) => NotificationModel(id: '$i', type: 'x', title: 'Title $i', body: 'Body $i', actionRoute: null, actionArguments: null, isRead: false, createdAt: DateTime.now()),
        ),
        hasMore: false,
        nextCursor: null,
      );

  @override
  Future<int> getUnreadCount() async => 12;

  @override
  Future<void> markRead(String id) async {}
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

void main() {
  late RequestsKit kit;

  setUp(() {
    Get.reset();
    Get.testMode = true;
    kit = RequestsKit();
    kit.t.when('GET', OutingPaths.notices, (_) => envelope({'items': const [], 'nextCursor': null}));
  });
  tearDown(Get.reset);

  testWidgets('push/pop under TemplateTransition keeps the N2 rows the same size', (t) async {
    Get.put<NotificationRepository>(_Repo());
    Get.put(NotificationController());
    Get.put<AuthController>(_Auth());
    Get.put<NotificationService>(_Svc());
    await t.pumpWidget(GetMaterialApp(
      theme: AppTheme.theme,
      customTransition: TemplateTransition(),
      transitionDuration: templateTransitionDuration,
      initialRoute: '/n',
      getPages: [
        GetPage(name: '/n', page: () => const NotificationsScreen(), customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration),
        GetPage(name: '/d', page: () => const Scaffold(body: Center(child: Text('DETAIL'))), customTransition: TemplateTransition(), transitionDuration: templateTransitionDuration),
      ],
    ));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final card = find.text('Title 0');
    Finder row() => find.ancestor(of: card, matching: find.byType(EntranceOnce)).first;
    expect(card, findsOneWidget);
    final s0 = t.getSize(row());
    Get.toNamed('/d');
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('DETAIL'), findsOneWidget);
    Get.back();
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    final s1 = t.getSize(row());
    await t.tap(card);
    await t.pump(const Duration(seconds: 1));
    final s2 = t.getSize(row());
    expect(s1, s0);
    expect(s2, s0);
    expect(t.takeException(), isNull);
  });
}
