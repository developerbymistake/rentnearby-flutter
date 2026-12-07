import 'dart:convert';
import 'dart:io';

import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/features/plan_limits/item_limit_actions.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:bakhli/models/plan_model.dart';
import 'package:bakhli/models/plan_purchase_result.dart';
import 'package:bakhli/models/store_product.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/real_phone.dart';

const String samplesDir = 'test/contract_samples/outings';

Map<String, dynamic> sample(String name) => jsonDecode(File('$samplesDir/$name').readAsStringSync()) as Map<String, dynamic>;

/// `/social/me.limits` of a Seeker; the numbers of the mock frames (Free 4 / 2, Plus 10 / 6).
SeekerItemLimits seekerLimits({
  String state = 'Free',
  int plansUsed = 3,
  int? plansLimit,
  int plansLocked = 0,
  int eventsUsed = 1,
  int? eventsLimit,
  int eventsLocked = 0,
  int ridesUsed = 0,
  int ridesLocked = 0,
  int joinOpen = 1,
  int? joinMax,
  bool? canUpgrade,
  bool genderOnly = false,
  bool womenOnlyOpen = false,
}) {
  final paid = const {'Plus', 'Trial', 'Cancelled', 'Grace', 'AdminGrant'}.contains(state);
  return SeekerItemLimits(
    plans: KindLimit(limit: plansLimit ?? (paid ? 10 : 4), used: plansUsed, locked: plansLocked, freeLimit: 4, paidLimit: 10),
    events: KindLimit(limit: eventsLimit ?? (paid ? 6 : 2), used: eventsUsed, locked: eventsLocked, freeLimit: 2, paidLimit: 6),
    rides: KindLimit(limit: paid ? 6 : 1, used: ridesUsed, locked: ridesLocked, freeLimit: 1, paidLimit: 6),
    joinRequests: KindLimit(limit: joinMax ?? (paid ? 10 : 3), used: joinOpen),
    planStateWire: state,
    genderOnlyTrips: genderOnly || paid,
    womenOnlyOpen: womenOnlyOpen,
    travelMode: paid,
    profileViews: paid,
    groupChat: paid,
    canUpgrade: canUpgrade ?? !paid,
  );
}

class FakeMe extends SocialMeController {
  FakeMe(SeekerItemLimits limits) : super(api: const SocialMeApi()) {
    set(limits);
  }

  int invalidations = 0;

  void set(SeekerItemLimits l) => me.value = SocialMe(itemLimits: l);

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> load() async {}

  @override
  Future<void> refreshQuiet() async => invalidations++;
}

PlanModel seekerFreePlan() => PlanModel.fromJson({
      'id': 'seeker_free',
      'code': 'SEEKER_FREE',
      'name': 'Free',
      'isDefault': true,
      'features': {
        'SeekerPlans': 4,
        'SeekerEvents': 2,
        'SeekerRides': 1,
        'SeekerFriendRequestsPerDay': 2,
        'SeekerOpenJoinRequests': 3,
        'SeekerNewChatsPerDay': 3,
        'SeekerGenderOnlyTrips': 0,
        'SeekerTravelMode': 0,
        'SeekerProfileViews': 0,
        'SeekerNearMe': 0,
      },
      'prices': [],
    }, 'Seeker');

PlanModel seekerPlusPlan({int trialDays = 0}) => PlanModel.fromJson({
      'id': 'seeker_plus',
      'code': 'SEEKER_PLUS',
      'name': 'Bakhli Plus',
      'isDefault': false,
      'trialDays': trialDays,
      'features': {
        'SeekerPlans': 10,
        'SeekerEvents': 6,
        'SeekerRides': 6,
        'SeekerFriendRequestsPerDay': 10,
        'SeekerOpenJoinRequests': 10,
        'SeekerNewChatsPerDay': 10,
        'SeekerGenderOnlyTrips': 1,
        'SeekerTravelMode': 1,
        'SeekerProfileViews': 1,
        'SeekerNearMe': 1,
      },
      'prices': [
        {'cycleMonths': 1, 'priceInr': 200, 'playBasePlanId': 'cycle-1m', 'playTrialOfferId': trialDays > 0 ? 'trial' : null},
      ],
      'playProductId': 'seeker_plus',
    }, 'Seeker');

final DateTime renewOn = DateTime(2027, 1, 2);

PlaySubInfo seekerPlay(String state, {bool auto = true, bool owns = true, DateTime? resumes}) => PlaySubInfo(
      state: state,
      autoRenewEnabled: auto,
      expiryAt: renewOn,
      trialEndsAt: null,
      productId: 'seeker_plus',
      basePlanId: 'cycle-1m',
      offerId: null,
      scheduledPlanName: null,
      scheduledAt: null,
      isTest: false,
      acknowledged: true,
      pausedAutoResumeAt: resumes,
      cancelReason: null,
      ownsActivePlan: owns,
    );

/// `/plans/me` of a Seeker per frame (S1-S5b).
abstract final class SeekerMe {
  static MyPlanModel free({bool trial = false}) => MyPlanModel(paymentEnabled: true, featureKey: 'Seeker', trialAvailable: trial, state: 'Free');

  static MyPlanModel plus() => MyPlanModel(
      paymentEnabled: true, featureKey: 'Seeker', planName: 'Bakhli Plus', isDefault: false, isPaid: true, source: 'Subscription', endsAt: renewOn, state: 'Plus', play: seekerPlay('SUBSCRIPTION_STATE_ACTIVE'));

  static MyPlanModel cancelled() => MyPlanModel(
      paymentEnabled: true,
      featureKey: 'Seeker',
      planName: 'Bakhli Plus',
      isDefault: false,
      isPaid: true,
      source: 'Subscription',
      endsAt: renewOn,
      state: 'Cancelled',
      play: seekerPlay('SUBSCRIPTION_STATE_CANCELED', auto: false));

  static MyPlanModel grace() => MyPlanModel(
      paymentEnabled: true,
      featureKey: 'Seeker',
      planName: 'Bakhli Plus',
      isDefault: false,
      isPaid: true,
      source: 'Subscription',
      endsAt: renewOn,
      state: 'Grace',
      play: seekerPlay('SUBSCRIPTION_STATE_IN_GRACE_PERIOD'));

  static MyPlanModel onHold({bool paused = false}) => MyPlanModel(
      paymentEnabled: true,
      featureKey: 'Seeker',
      state: 'OnHold',
      play: seekerPlay(paused ? 'SUBSCRIPTION_STATE_PAUSED' : 'SUBSCRIPTION_STATE_ON_HOLD', owns: false, resumes: paused ? DateTime(2027, 1, 20) : null));

  static MyPlanModel ended() =>
      MyPlanModel(paymentEnabled: true, featureKey: 'Seeker', state: 'Ended', play: seekerPlay('SUBSCRIPTION_STATE_EXPIRED', owns: false, auto: false));

  static MyPlanModel grant() =>
      MyPlanModel(paymentEnabled: true, featureKey: 'Seeker', planName: 'Bakhli Plus', isDefault: false, isPaid: true, source: 'AdminGrant', endsAt: renewOn, state: 'AdminGrant');

  static MyPlanModel off() => const MyPlanModel(paymentEnabled: false, featureKey: 'Seeker', state: 'PaymentOff');
}

class SeekerPlans extends PlanController {
  SeekerPlans({this.price = '₹199', this.trial});

  final String? price;
  final StoreOffer? trial;
  int manageCalls = 0;
  int restoreCalls = 0;
  final List<(String, int, bool)> purchases = [];

  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  Future<void> refreshPlan({bool force = false}) async {}
  @override
  Future<void> loadCatalog({bool force = false}) async {}
  @override
  Future<void> loadHistory() async {}
  @override
  Future<void> loadStore({bool force = false}) async {}
  @override
  Future<void> restorePurchases({bool force = false, bool userInitiated = false}) async => restoreCalls++;
  @override
  bool get isPlay => true;
  @override
  Future<void> openManageSubscription() async => manageCalls++;
  @override
  Future<void> purchase(PlanModel plan, int cycleMonths, String? couponCode, {bool useTrial = false}) async => purchases.add((plan.id, cycleMonths, useTrial));
  @override
  StorePrice? storePriceFor(PlanModel plan, int cycleMonths) =>
      price == null || cycleMonths != 1 ? null : StorePrice(formatted: price!, raw: 199, currencyCode: 'INR', billingPeriod: 'P1M');
  @override
  StoreOffer? trialOfferFor(PlanModel plan) => trial;
  @override
  Future<QuoteResult> quote(String planId, int cycleMonths, String? couponCode, {bool useTrial = false}) async => QuoteSuccess(PlanQuote(
        planId: planId,
        planName: 'Bakhli Plus',
        cycleMonths: cycleMonths,
        intent: 'New',
        listPriceInr: 200,
        discountInr: 0,
        creditInr: 0,
        payableInr: 200,
        grantedDays: 30,
        requiresPayment: true,
        couponCode: null,
        autoCoupon: false,
        provider: 'Play',
        isTrial: useTrial,
        playReplacementMode: null,
        storePriceRequired: true,
      ));
}

SeekerPlans installSeeker(MyPlanModel me, {String? price = '₹199', StoreOffer? trial, int trialDays = 0}) {
  final c = SeekerPlans(price: price, trial: trial);
  Get.put<PlanController>(c);
  c.myPlan.value = me;
  c.catalog.value = PlanCatalogModel({'Seeker': [seekerFreePlan(), seekerPlusPlan(trialDays: trialDays)]}, paymentProvider: 'Play');
  c.storeState.value = StoreState.ready;
  return c;
}

FakeMe installMe(SeekerItemLimits l) => Get.put<SocialMeController>(FakeMe(l)) as FakeMe;

class RecordingActions extends ItemLimitActions {
  final List<String> calls = [];
  bool deleteResult = true;
  ItemKind? requestsKind;

  @override
  void openPlans() => calls.add('plans');
  @override
  Future<void> openManagePlay() async => calls.add('play');
  @override
  void openMyItems(ItemKind kind) => calls.add('mine:${kind.wire}');
  @override
  void openSentRequests({ItemKind? kind}) {
    requestsKind = kind;
    calls.add('requests');
  }
  @override
  Future<bool> deleteItem(BuildContext context, String tripId, ItemKind kind) async {
    calls.add('delete:$tripId');
    return deleteResult;
  }
}

Future<void> pumpAt(WidgetTester t, Widget child, {Size size = const Size(392, 800), double scale = 1.0}) async {
  await t.pumpWidget(const SizedBox.shrink());
  await pumpPhone(t, child, size: size, textScale: scale, toastHost: true);
  await settle(t);
}

Future<void> settle(WidgetTester t) async {
  await t.pump();
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// A page with one button that opens [open] from a real context (sheets need a Navigator below the app).
Widget opener(Future<void> Function(BuildContext c) open) => Scaffold(
      body: Builder(builder: (c) => Center(child: TextButton(key: const ValueKey('open'), onPressed: () => open(c), child: const Text('open')))),
    );

Future<void> openIt(WidgetTester t) async {
  await t.tap(find.byKey(const ValueKey('open')));
  await settle(t);
}

const Set<String> billingWords = {'lock', 'Lock', 'subscri', 'Subscri', 'Plus', 'plus', 'billing', 'payment', 'Payment'};
