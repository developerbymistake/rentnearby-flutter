import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/features/social/shared/data/social_me_api.dart';
import 'package:bakhli/features/social/shared/social_me_controller.dart';
import 'package:bakhli/features/social/shared/social_models.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:bakhli/models/plan_model.dart';

PlanModel seekerFree() => PlanModel.fromJson({
      'id': 'b1000000-0000-0000-0000-000000000501',
      'code': 'SEEKER_FREE',
      'name': 'Free',
      'isDefault': true,
      'features': {
        'SeekerPlans': 4,
        'SeekerEvents': 2,
        'SeekerFriendRequestsPerDay': 2,
        'SeekerOpenJoinRequests': 3,
        'SeekerNewChatsPerDay': 3,
        'SeekerGenderOnlyTrips': 0,
        'SeekerNearMe': 0,
        'SeekerTravelMode': 0,
        'SeekerProfileViews': 0,
        'SeekerGroupChat': 0,
      },
      'prices': [],
    }, 'Seeker');

PlanModel seekerPlus() => PlanModel.fromJson({
      'id': 'b1000000-0000-0000-0000-000000000502',
      'code': 'SEEKER_PLUS',
      'name': 'Bakhli Plus',
      'tagline': 'More plans and events',
      'isDefault': false,
      'features': {
        'SeekerPlans': 10,
        'SeekerEvents': 6,
        'SeekerFriendRequestsPerDay': 10,
        'SeekerOpenJoinRequests': 10,
        'SeekerNewChatsPerDay': 10,
        'SeekerGenderOnlyTrips': 1,
        'SeekerNearMe': 1,
        'SeekerTravelMode': 1,
        'SeekerProfileViews': 1,
        'SeekerGroupChat': 1,
      },
      'prices': [
        {'cycleMonths': 1, 'priceInr': 200, 'playBasePlanId': 'cycle-1m'},
      ],
      'playProductId': 'seeker_plus',
    }, 'Seeker');

class FakePlanController extends PlanController {
  FakePlanController({bool paid = false, bool paymentEnabled = true}) {
    catalog.value = PlanCatalogModel({'Seeker': [seekerFree(), seekerPlus()]});
    myPlan.value = MyPlanModel(paymentEnabled: paymentEnabled, featureKey: 'Seeker', isPaid: paid, isDefault: !paid, planName: paid ? 'Bakhli Plus' : 'Free');
  }

  final List<(String, int)> bought = [];

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> refreshPlan({bool force = false}) async {}

  @override
  Future<void> loadCatalog({bool force = false}) async {}

  @override
  Future<void> purchase(PlanModel plan, int cycleMonths, String? couponCode, {bool useTrial = false}) async => bought.add((plan.id, cycleMonths));
}

class FakeSocialMeController extends SocialMeController {
  FakeSocialMeController(SocialMe start) : super(api: const SocialMeApi()) {
    me.value = start;
  }

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> refreshQuiet() async {}

  @override
  Future<void> load() async {}
}

SeekerItemLimits _items({required bool canUpgrade, bool groupChat = false}) => SeekerItemLimits(
      plans: KindLimit.zero,
      events: KindLimit.zero,
      joinRequests: KindLimit.zero,
      planStateWire: 'Free',
      groupChat: groupChat,
      canUpgrade: canUpgrade,
    );

SocialMe freeLimits({bool canUpgrade = true}) => SocialMe(itemLimits: _items(canUpgrade: canUpgrade));

SocialMe plusLimits() => SocialMe(itemLimits: _items(canUpgrade: false, groupChat: true), plus: const PlusState(isPlus: true));

SocialMe groupChatMe({required bool groupChat}) =>
    SocialMe(itemLimits: _items(canUpgrade: true, groupChat: groupChat), plus: PlusState(isPlus: groupChat));
