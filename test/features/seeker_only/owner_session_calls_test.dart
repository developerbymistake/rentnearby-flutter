import 'package:bakhli/config/app_routes.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/features/buddy/buddy_bindings.dart';
import 'package:bakhli/features/buddy/notices/controllers/notices_controller.dart';
import 'package:bakhli/features/buddy/offline/expense_queue_service.dart';
import 'package:bakhli/features/owner_core/session/owner_session_hooks.dart';
import 'package:bakhli/config/app_tabs.dart';
import 'package:bakhli/config/offline_copy.dart';
import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/features/explore/home/destinations_store.dart';
import 'package:bakhli/features/explore/home/explore_home_controller.dart';
import 'package:bakhli/features/happening/happening_controller.dart';
import 'package:bakhli/features/owner_core/session/shell_teardown.dart';
import 'package:bakhli/features/seeker_home/seeker_home_bindings.dart';
import 'package:bakhli/features/outings/controllers/my_outings_controller.dart';
import 'package:bakhli/features/trip/enquiries/my_enquiry_count_controller.dart';
import 'package:bakhli/features/trip/traveller_session.dart';
import 'package:bakhli/navigation/traveller_gate.dart';
import 'package:bakhli/services/trip_push_sync.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../support/owner_fakes.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Trips extends MyOutingsController {
  int loads = 0;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> reloadAll() async {
    loads++;
  }
}

class _Count extends MyEnquiryCountController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

_Auth _as(String role) {
  final a = _Auth();
  Get.put<AuthController>(a);
  a.roleKey.value = role;
  return a;
}

void main() {
  setUpAll(() => initTestStorage('owner_session_calls_test'));
  setUp(() {
    Get.testMode = true;
    OwnerSessionHooks.refreshHome = () async {};
  });
  tearDown(() {
    OwnerSessionHooks.refreshHome = () async {};
    Get.reset();
  });

  test('SeekerHomeBindings: an owner gets no Explore controller and no trips list', () {
    for (final role in [UserRoleKeys.stayOwner, UserRoleKeys.taxiDriver]) {
      Get.reset();
      _as(role);
      SeekerHomeBindings.ensure();
      expect(Get.isRegistered<ExploreHomeController>(), isFalse, reason: role);
      expect(Get.isRegistered<MyOutingsController>(), isFalse, reason: role);
    }
  });

  test('the seeker feed condition is open for a seeker', () {
    _as(UserRoleKeys.seeker);
    expect(TravellerGate.allowed, isTrue);
  });

  test('BuddyBindings for a non-traveller registers the shared inbox only', () {
    _as(UserRoleKeys.stayOwner);
    BuddyBindings.ensure(traveller: false);
    expect(Get.isRegistered<NoticesController>(), isTrue);
    expect(Get.isRegistered<ExpenseQueueService>(), isFalse);
  });

  test('TripPushSync: a driver push never reloads My Trips for a driver', () {
    _as(UserRoleKeys.taxiDriver);
    final trips = _Trips();
    Get.put<MyOutingsController>(trips);
    TripPushSync.refreshNow(AppRoutes.taxiRequests);
    expect(trips.loads, 0);
  });

  test('TripPushSync: the same push reloads My Trips for a seeker', () {
    _as(UserRoleKeys.seeker);
    final trips = _Trips();
    Get.put<MyOutingsController>(trips);
    TripPushSync.refreshNow(AppRoutes.taxiRequests);
    expect(trips.loads, 1);
  });

  test('TravellerSession.clear removes traveller controllers and trip caches, keeps the city catalog', () {
    final box = GetStorage();
    box.write('trip_list_cache_u', '[]');
    box.write('trip_today_t1', '{}');
    box.write('trip_cities_cache', '{}');
    Get.put<MyOutingsController>(_Trips(), permanent: true);
    Get.put<MyEnquiryCountController>(_Count());
    TravellerSession.clear();
    expect(Get.isRegistered<MyOutingsController>(), isFalse);
    expect(Get.isRegistered<MyEnquiryCountController>(), isFalse);
    expect(box.hasData('trip_list_cache_u'), isFalse);
    expect(box.hasData('trip_today_t1'), isFalse);
    expect(box.hasData('trip_cities_cache'), isTrue);
  });

  void putExploreState() {
    Get.put(ExploreHomeController());
    Get.put(DestinationsStore());
    Get.put(HappeningController());
    OfflineCopy.set(AppTabs.happening, true);
  }

  void expectExploreCleared() {
    expect(Get.isRegistered<ExploreHomeController>(), isFalse);
    expect(Get.isRegistered<DestinationsStore>(), isFalse);
    expect(Get.isRegistered<HappeningController>(), isFalse);
    expect(OfflineCopy.has(AppTabs.happening), isFalse);
  }

  test('TravellerSession.clear removes Explore, destinations, Happening and the offline copy', () {
    putExploreState();
    TravellerSession.clear();
    expectExploreCleared();
  });

  test('the seeker shell teardown removes Explore, destinations, Happening and the offline copy', () {
    _as(UserRoleKeys.seeker);
    ShellTeardown.reset();
    SeekerHomeBindings.ensure();
    putExploreState();
    ShellTeardown.run(ShellKind.seeker);
    expectExploreCleared();
    ShellTeardown.reset();
  });
}
