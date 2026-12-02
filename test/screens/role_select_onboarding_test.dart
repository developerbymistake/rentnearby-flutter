import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/models/role_model.dart';
import 'package:bakhli/screens/role_select_screen.dart';
import 'package:bakhli/widgets/role_option_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../features/social/shared/social_test_support.dart';
import '../support/buddy_render.dart';
import '../support/page_keyboard_probe.dart';

// Mock O6: role choice on the onboarding shell, segment 2 of the Traveller bar, no back in normal mode.
class _Auth extends AuthController {
  String? chosen;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<List<RoleModel>> fetchRoles() async => const [
        RoleModel(key: 'SEEKER', name: 'Traveller', description: 'Plan trips and travel with friends', sortOrder: 1),
        RoleModel(key: 'STAY_OWNER', name: 'Stay Owner', description: 'List your stay and get enquiries', sortOrder: 2),
        RoleModel(key: 'TAXI_DRIVER', name: 'Taxi Driver', description: 'Get taxi requests from travellers', sortOrder: 3),
      ];

  @override
  Future<RoleActionResult> chooseRole(String roleKey) async {
    chosen = roleKey;
    return RoleActionResult.failed;
  }
}

class _Loc extends LocationController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Tabs extends TabConfigController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  for (final size in const [Size(320, 568), Size(360, 640), Size(600, 960)]) {
    testWidgets('O6 at ${size.width.toInt()}x${size.height.toInt()} text 1.3: bar 2 of 4, Traveller preselected, Continue sends the pick', (t) async {
      Get.put<TabConfigController>(_Tabs());
      Get.put<LocationController>(_Loc(), permanent: true);
      final auth = Get.put<AuthController>(_Auth()) as _Auth;
      await pumpSocial(t, const RoleSelectScreen(), size: size, textScale: pageProbeTextScale);
      final bar = t.widget<FlowStepBar>(find.byType(FlowStepBar));
      expect((bar.count, bar.index), (ObLook.travellerSegments, ObLook.segRole));
      expect(find.text('Select your role'), findsOneWidget);
      expect(find.text('A later change needs approval.'), findsOneWidget);
      expect(find.byKey(OnboardingTopBar.backKey), findsNothing);
      expect(find.byType(RoleOptionCard), findsNWidgets(3));
      expect(find.text('Traveller'), findsOneWidget);
      expect(find.text('Seeker'), findsNothing);
      expect(find.text('You can change this once, before you submit.'), findsNothing);
      await t.ensureVisible(find.text('Taxi Driver'));
      await settle(t);
      await t.tap(find.text('Taxi Driver'));
      await settle(t);
      expect(find.text('You can change this once, before you submit.'), findsOneWidget);
      await t.tap(find.byKey(OnboardingBottom.buttonKey));
      await settle(t);
      expect(auth.chosen, 'TAXI_DRIVER');
      expect(t.takeException(), isNull);
      await drain(t);
    });
  }
}
