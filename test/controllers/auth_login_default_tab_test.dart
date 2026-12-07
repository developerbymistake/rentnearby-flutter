import 'dart:convert';

import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:bakhli/services/notification_service.dart';
import 'package:bakhli/services/storage_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../features/social/shared/social_test_support.dart' show installServer;
import '../support/owner_fakes.dart';

class _Notif extends NotificationService {
  @override
  // ignore: must_call_super
  Future<void> onInit() async {}

  @override
  Future<void> registerTokenAfterLogin() async {}
}

String _token() => 'x.${base64Url.encode(utf8.encode(jsonEncode({'role': 'SEEKER'})))}.y';

void main() {
  setUpAll(() async {
    await initTestStorage('login_default_tab');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'), (_) async => null);
    ApiService.init();
  });

  setUp(() {
    Get.testMode = true;
    Get.put<TabConfigController>(FakeTabs());
    Get.put<NotificationService>(_Notif());
    StorageService.clearUser();
  });
  tearDown(Get.reset);

  Future<bool> login(AuthController auth, String id) {
    installServer().on('POST', '/auth/phone/complete-onboarding', {
      'token': _token(),
      'user': {'id': id, 'phoneNumber': '9000000000', 'role': 'SEEKER', 'roleConfirmed': true, 'createdAt': '2026-01-01T00:00:00Z'},
    });
    return auth.createOnboardingAccount(phone: '9000000000', name: 'Asha');
  }

  test('a login after a logout starts on the default tab (Home for a traveller too); a refresh of the same session keeps the tab', () async {
    final auth = Get.put<AuthController>(FakeAuth());
    // What a logout leaves behind: no user, the tab the person was on.
    auth.tabIndex.value = AppTabs.profile;
    expect(await login(auth, 'user-b'), isTrue);
    expect(auth.tabIndex.value, AppTabs.home);
    expect(auth.landingTab, AppTabs.home);

    auth.tabIndex.value = AppTabs.profile;
    expect(await login(auth, 'user-b'), isTrue);
    expect(auth.tabIndex.value, AppTabs.profile);
  });
}
