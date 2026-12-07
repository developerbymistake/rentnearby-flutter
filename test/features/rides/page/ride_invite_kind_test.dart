import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/outings/outing_nav.dart';
import 'package:bakhli/features/outings/outing_route_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  tearDown(Get.reset);

  for (final kind in OutingKind.values) {
    testWidgets('Invite friends opens with the kind of the ${kind.wire} (its own words on the invite screen)', (tester) async {
      Map<String, dynamic>? seen;
      await tester.pumpWidget(GetMaterialApp(
        home: const SizedBox(),
        getPages: [
          GetPage(
            name: OutingRouteNames.inviteFriends,
            page: () {
              seen = OutingNav.args();
              return const SizedBox();
            },
          ),
        ],
      ));
      OutingNav.openInviteFriends<void>('t1', kind: kind);
      await tester.pumpAndSettle();
      expect(OutingNav.tripIdOf(seen), 't1');
      expect(OutingKind.parse(seen?[OutingRouteArgs.kind]), kind);
    });
  }
}
