import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/location_controller.dart';
import 'package:bakhli/controllers/profile_photo_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/models/city_model.dart';
import 'package:bakhli/models/role_model.dart';
import 'package:bakhli/models/user_model.dart';
import 'package:bakhli/screens/basic_details_screen.dart';
import 'package:bakhli/screens/login_screen.dart';
import 'package:bakhli/screens/onboarding_screen.dart';
import 'package:bakhli/screens/role_select_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';

import '../../../../support/buddy_render.dart';
import '../../../../support/five_sizes.dart';
import '../../../../support/keyboard_probe.dart';
import '../../../../support/onboarding_walk.dart';
import '../../shared/social_test_support.dart';

// One golden per Traveller frame of Mode/onboarding_flow_mock.html (lane ON-T), files named after the frame ids.
// Rendered with --update-goldens --dart-define=UI_SCALE=approved in the render step, then compared with the mock.
const _sizes = [Size(360, 800), Size(411, 891)];

class _Auth extends FakeAuth {
  int? waitOnNext;

  @override
  Future<bool> sendLoginOtp(String phone) async {
    isLoading.value = false;
    otpWaitSeconds = waitOnNext;
    return waitOnNext == null;
  }

  @override
  Future<String?> verifyLoginOtp(String phone, String otp) async => 'Incorrect OTP. Please check and try again.';

  @override
  Future<List<RoleModel>> fetchRoles() async => const [
        RoleModel(key: 'SEEKER', name: 'Traveller', description: 'Plan trips and travel with friends', sortOrder: 1),
        RoleModel(key: 'STAY_OWNER', name: 'Stay Owner', description: 'List your stay and get enquiries', sortOrder: 2),
        RoleModel(key: 'TAXI_DRIVER', name: 'Taxi Driver', description: 'Get taxi requests from travellers', sortOrder: 3),
      ];
}

class _Tabs extends TabConfigController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Loc extends LocationController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<CityModel?> ensureGpsCity() => Future.value(gpsCity.value);
}

final _pages = [for (final r in [AppRoutes.main, AppRoutes.roleSelect, AppRoutes.login]) GetPage(name: r, page: () => Scaffold(body: Text('page $r')))];

late _Auth _auth;

void _base() {
  Get.put<TabConfigController>(_Tabs());
  _auth = Get.put<AuthController>(_Auth()) as _Auth;
  _auth.signupUsername.value = 'ved.sharma21';
  _auth.user.value = UserModel(id: 'me', phoneNumber: '9876543210', name: 'Ved Sharma', username: 'ved.sharma21', createdAt: DateTime(2026), role: UserRoleKeys.seeker, roleConfirmed: true, profileCompleted: false);
  final loc = Get.put<LocationController>(_Loc(), permanent: true);
  loc.gpsCityDistrict.value = DistrictModel(id: 'd1', name: 'Nainital', stateName: 'Uttarakhand');
  loc.gpsCity.value = CityModel(id: 'c1', districtId: 'd1', name: 'Haldwani');
}

Future<void> _shot(WidgetTester t, String frame, Size size) async {
  await settle(t);
  await expectLater(find.byType(GetMaterialApp), matchesGoldenFile('goldens/${frame}_${sizeLabel(size)}.png'));
}

Future<void> _tapText(WidgetTester t, String text) async {
  await t.tap(find.text(text).last);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  for (final size in _sizes) {
    final tag = sizeLabel(size);

    testWidgets('O2 O2b O3 O3b O3d O3c $tag', (t) async {
      _base();
      await pumpSocial(t, const LoginScreen(), size: size, pages: _pages);
      await t.enterText(find.byKey(const ValueKey('login_phone')), '987654321');
      await t.tap(find.bySemanticsLabel('I agree to the Terms of Service and Privacy Policy'));
      await setKeyboardInset(t, 250);
      await _shot(t, 'O2', size);
      await setKeyboardInset(t, 0);
      await t.enterText(find.byKey(const ValueKey('login_phone')), '9876543210');
      await _tapText(t, 'Send OTP');
      await _shot(t, 'O2b', size);
      await _tapText(t, 'Confirm');
      await t.enterText(find.byType(Pinput), '4');
      await t.pump(const Duration(seconds: 18));
      await _shot(t, 'O3', size);
      await t.enterText(find.byType(Pinput), '1234');
      await t.pump(const Duration(milliseconds: 300));
      await _shot(t, 'O3b', size);
      await t.pump(const Duration(seconds: 50));
      await _shot(t, 'O3d', size);
      await t.enterText(find.byType(Pinput), '1234');
      await t.pump(const Duration(seconds: 5));
      await t.enterText(find.byType(Pinput), '1234');
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, 'O3c', size);
      await _tapText(t, 'Go Back');
      await drain(t);
    });

    testWidgets('O4 O4k O5 $tag', (t) async {
      _base();
      Get.put(ProfilePhotoController());
      await pumpSocial(t, const SizedBox(), size: size, pages: _pages);
      Get.to<void>(() => const BasicDetailsScreen(), arguments: {'phone': '9876543210'}, transition: Transition.noTransition, duration: Duration.zero);
      await t.pump(const Duration(milliseconds: 700));
      await t.enterText(find.byKey(OnboardingWalk.basicNameKey), 'Ved Sharma');
      FocusManager.instance.primaryFocus?.unfocus();
      await _shot(t, 'O4', size);
      await t.showKeyboard(find.byKey(OnboardingWalk.basicNameKey));
      await setKeyboardInset(t, 250);
      await _shot(t, 'O4k', size);
      await setKeyboardInset(t, 0);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t);
      await t.tap(find.text('Add a photo'));
      await settle(t);
      await _shot(t, 'O5', size);
      await drain(t);
    });

    testWidgets('O6 $tag', (t) async {
      _base();
      await pumpSocial(t, const RoleSelectScreen(), size: size, pages: _pages);
      await _shot(t, 'O6', size);
      await drain(t);
    });

    testWidgets('O8 O8b O8c O8d O10 O10k O10e $tag', (t) async {
      final server = installServer();
      server.refuse('PUT', '/social/me/onboarding', status: 400, type: 'Under18', message: 'Bakhli is for people who are 18 or over.');
      _base();
      await pumpSocial(t, const OnboardingScreen(), size: size, pages: _pages);
      await _shot(t, 'O8', size);
      await t.tap(find.byKey(const ValueKey('ob_month')));
      await settle(t);
      await _shot(t, 'O8b', size);
      await t.tap(find.text('October').last);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('ob_year')));
      await settle(t);
      await _shot(t, 'O8c', size);
      await t.tap(find.text('${DateTime.now().year - 18}').last);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('ob_gender_Male')));
      await _shot(t, 'O8d', size);
      await t.tap(find.byKey(OnboardingBottom.buttonKey));
      await settle(t);
      OnboardingWalk.controllerOf(t).about.value = 'Weekend trekker. Happy to share a cab.';
      await _shot(t, 'O10', size);
      await t.showKeyboard(find.byKey(const ValueKey('ob_about')));
      await setKeyboardInset(t, 250);
      await _shot(t, 'O10k', size);
      await setKeyboardInset(t, 0);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t);
      await t.tap(find.byKey(OnboardingBottom.buttonKey));
      await t.pump(const Duration(milliseconds: 400));
      await _shot(t, 'O10e', size);
      await drain(t);
    });
  }
}
