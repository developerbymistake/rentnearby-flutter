import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

class _Auth extends AuthController {
  _Auth({required this.traveller});

  final bool traveller;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  bool canOpenRoute(String route) => traveller || !AppRoutes.travellerOnly.contains(route);
}

/// The data of the `friend_new_outing` push of the server.
Map<String, dynamic> _push() => {'notification_type': 'friend_new_outing', 'action_route': '/outing', 'action_args_json': '{"tripId":"t1"}'};

void main() {
  final opened = <Object?>[];

  Future<void> app(WidgetTester t, {required bool traveller}) async {
    opened.clear();
    Get.put<AuthController>(_Auth(traveller: traveller));
    GetPage<void> stub(String name) => GetPage(
          name: name,
          page: () {
            opened.add(Get.arguments);
            return Scaffold(body: Text(name));
          },
        );
    await t.pumpWidget(GetMaterialApp(
      initialRoute: AppRoutes.main,
      getPages: [stub(AppRoutes.main), stub(OutingRouteNames.page), stub(AppRoutes.notifications)],
    ));
    await t.pumpAndSettle();
    opened.clear();
  }

  tearDown(Get.reset);

  testWidgets('tapping the friend push opens that trip or event page', (t) async {
    await app(t, traveller: true);
    NotificationService().dispatchTapForTest(_push());
    await t.pumpAndSettle();
    expect(Get.currentRoute, OutingRouteNames.page);
    expect(opened.single, {'tripId': 't1'});
  });

  testWidgets('an account that cannot use traveller pages lands on the inbox, never on the item', (t) async {
    await app(t, traveller: false);
    NotificationService().dispatchTapForTest(_push());
    await t.pumpAndSettle();
    expect(Get.currentRoute, AppRoutes.notifications);
    expect(find.text(OutingRouteNames.page), findsNothing);
  });
}
