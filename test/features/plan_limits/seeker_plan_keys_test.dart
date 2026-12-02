import 'package:bakhli/features/plan_limits/seeker_plan_keys.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:bakhli/widgets/plan_words.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'plan_limits_kit.dart';

// Moved with seeker_plan_keys.dart from social/c/plus (RR-12); the Settings Plus row line reads the owner plan words.
void main() {
  tearDown(Get.reset);

  group('Settings Plus row line', () {
    test('free seeker has no status line', () {
      installSeeker(SeekerMe.free());
      expect(SeekerPlanKeys.statusLine(), isNull);
    });

    test('Plus, grace, on hold and ended read the owner plan words', () {
      installSeeker(SeekerMe.plus());
      expect(SeekerPlanKeys.statusLine(), PlanWords.renewsOn(renewOn));
      Get.reset();
      installSeeker(SeekerMe.grace());
      expect(SeekerPlanKeys.statusLine(), PlanWords.paymentIssue);
      Get.reset();
      installSeeker(SeekerMe.onHold());
      expect(SeekerPlanKeys.statusLine(), PlanWords.paymentOnHold);
      Get.reset();
      installSeeker(SeekerMe.ended());
      expect(SeekerPlanKeys.statusLine(), PlanWords.subscriptionEnded);
    });

    test('another feature key is not read as a seeker plan', () {
      installSeeker(const MyPlanModel(paymentEnabled: true, featureKey: 'Stay', state: 'Plus'));
      expect(SeekerPlanKeys.statusLine(), isNull);
      expect(SeekerPlanKeys.seekerPlan(), isNull);
    });
  });

  test('keys are the new Seeker catalog keys (arch/04 3.1, ARCH 7.1)', () {
    expect(SeekerPlanKeys.plansLimit, 'SeekerPlans');
    expect(SeekerPlanKeys.eventsLimit, 'SeekerEvents');
    expect(SeekerPlanKeys.friendRequests, 'SeekerFriendRequestsPerDay');
    expect(SeekerPlanKeys.joinRequests, 'SeekerOpenJoinRequests');
    expect(SeekerPlanKeys.newChats, 'SeekerNewChatsPerDay');
    expect(SeekerPlanKeys.travelMode, 'SeekerTravelMode');
    expect(SeekerPlanKeys.profileViews, 'SeekerProfileViews');
  });

  test('paid and free values come from the catalog, null before it loads', () {
    expect(SeekerPlanKeys.paid(SeekerPlanKeys.plansLimit), isNull);
    installSeeker(SeekerMe.free());
    expect(SeekerPlanKeys.paid(SeekerPlanKeys.plansLimit), 10);
    expect(SeekerPlanKeys.free(SeekerPlanKeys.eventsLimit), 2);
    expect(SeekerPlanKeys.plusPlan(SeekerPlanKeys.plans!.catalog.value)!.prices.length, 1);
  });
}
