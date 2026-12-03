import 'dart:async';

import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/outings/data/outing_paths.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/owner_fakes.dart' show FakeAuth;
import '../../social/shared/social_test_support.dart' show initSocialTestStorage;
import 'explore_home_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.testMode = true;
    Get.reset();
  });
  tearDown(Get.reset);

  test('the user arriving while the first load runs does not leave the skeleton up', () async {
    final kit = ExploreRepoKit();
    final gate = Completer<void>();
    kit.transport.gate = gate;
    kit.transport.when('GET', OutingPaths.explore, (_) => envelope(exploreHomeJson()));
    final auth = Get.put<AuthController>(FakeAuth()) as FakeAuth;
    final c = Get.put(ExploreHomeController(repository: kit.repo));

    final first = c.load();
    auth.signIn(role: 'SEEKER');
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await first;
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(c.firstLoading.value, isFalse);
    expect(c.home.value, isNotNull);
  });

  test('an answer that cannot be read shows the error card, not an endless skeleton', () async {
    final kit = ExploreRepoKit();
    kit.transport.when('GET', OutingPaths.explore, (_) => throw StateError('bad answer'));
    final c = Get.put(ExploreHomeController(repository: kit.repo, userIdOf: () => 'user-a'));

    await c.load();

    expect(c.firstLoading.value, isFalse);
    expect(c.failed.value || c.offline.value, isTrue);
  });
}
