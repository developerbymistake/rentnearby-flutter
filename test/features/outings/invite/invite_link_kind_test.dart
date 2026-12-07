import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  Future<Map<String, dynamic>?> open(WidgetTester t, Future<void>? Function() go) async {
    Map<String, dynamic>? args;
    await t.pumpWidget(GetMaterialApp(
      home: const SizedBox.shrink(),
      getPages: [
        GetPage(
          name: OutingRouteNames.inviteLink,
          page: () {
            args = Map<String, dynamic>.from(Get.arguments as Map);
            return const SizedBox.shrink();
          },
        ),
      ],
    ));
    go();
    await t.pumpAndSettle();
    return args;
  }

  for (final kind in OutingKind.values) {
    testWidgets('the page Share of a private ${kind.wire} opens the invite link with its kind', (t) async {
      final args = await open(t, () => OutingNav.openInviteLink('trip-1', kind: kind));
      expect(args?[OutingRouteArgs.tripId], 'trip-1');
      expect(OutingKind.parse(args?[OutingRouteArgs.kind]), kind);
    });
  }
}
