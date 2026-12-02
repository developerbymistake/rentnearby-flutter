import 'dart:convert';
import 'dart:io';

import 'package:bakhli/controllers/plan_controller.dart';
import 'package:bakhli/features/outings/data/outing_errors.dart';
import 'package:bakhli/features/outings/models/outing_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_gate.dart';
import 'package:bakhli/features/plan_limits/item_limit_models.dart';
import 'package:bakhli/features/plan_limits/item_limit_sheet.dart';
import 'package:bakhli/features/plan_limits/locked_item_parts.dart';
import 'package:bakhli/features/plan_limits/locked_items_banner.dart';
import 'package:bakhli/features/plan_limits/locked_items_sheet.dart';
import 'package:bakhli/features/plan_limits/plan_state_strip.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/owner_core/plan/plan_card_state.dart';
import 'package:bakhli/models/my_plan_model.dart';
import 'package:bakhli/models/plan_purchase_result.dart';
import 'package:bakhli/screens/plan_history_screen.dart';
import 'package:bakhli/screens/plans_billing_screen.dart';
import 'package:bakhli/features/social/shared/widgets/plus_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../outings/create/create_frames.dart';
import '../outings/create/create_test_kit.dart';
import 'plan_limits_kit.dart';

// One golden per frame of profile_settings_mock.html (S1-S9, L1-L11), at the mock phone size; file = frame id.
// Rendered with --dart-define=UI_SCALE=approved and compared by eye with the frame before the gate (W5).
const Size _frame = Size(392, 780);
final Set<String> _frames = {};

bool _isAsset(ImageProvider p) => p is AssetBundleImageProvider || (p is ResizeImage && _isAsset(p.imageProvider));

// Decodes every asset image on screen so the capture never depends on which test ran first.
Future<void> _decodeArt(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image, skipOffstage: false).evaluate().toList()) {
      final image = (e.widget as Image).image;
      if (_isAsset(image)) await precacheImage(image, e);
    }
  });
  await settle(t);
}

// Captures the whole app (GetMaterialApp: Navigator, sheets and toasts included), never a box below the Navigator.
Future<void> _golden(WidgetTester t, String id, Widget screen, {Future<void> Function(WidgetTester t)? arrange}) async {
  _frames.add(id);
  await pumpAt(t, screen, size: _frame);
  await _decodeArt(t);
  if (arrange != null) await arrange(t);
  await settle(t);
  await _decodeArt(t);
  await expectLater(find.byType(GetMaterialApp), matchesGoldenFile('goldens/$id.png'));
}

Widget _trips(List<Widget> children) => Scaffold(body: SafeArea(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))));

PurchaseStatus _status(String status, {DateTime? endsAt}) => PurchaseStatus(
      purchaseId: 'p1',
      status: status,
      planName: 'Bakhli Plus',
      grantedDays: 30,
      endsAt: endsAt,
      failureReason: null,
      grantBlockedReason: null,
      provider: 'Play',
    );

LimitData _limit(ItemKind k, String state, {int used = 4, int limit = 4, int locked = 0, bool up = true, DateTime? endsAt}) => LimitData(
      kind: k,
      limit: limit,
      used: used,
      locked: locked,
      freeLimit: k == ItemKind.event ? 2 : 4,
      paidLimit: k == ItemKind.event ? 6 : 10,
      canUpgrade: up,
      planStateWire: state,
      endsAt: endsAt,
    );

void main() {
  useBuddyRenderScale();

  setUp(() {
    final a = RecordingActions();
    ItemLimitGate.actions = a;
    PlusGate.actions = a;
    LockedParts.actions = a;
    LockedItemsSheet.actions = a;
    LockedItemsSheet.load = () async => OutingOk(LockedItems.fromJson(sample('locked_items.json')));
  });

  tearDown(() {
    ItemLimitGate.debugReset();
    Get.reset();
  });

  void seeker(MyPlanModel me, SeekerItemLimits l) {
    installSeeker(me);
    installMe(l);
  }

  testWidgets('S1', (t) async {
    seeker(SeekerMe.free(), seekerLimits());
    await _golden(t, 'S1', const PlansBillingScreen());
  });

  testWidgets('S1b', (t) async {
    seeker(SeekerMe.free(), seekerLimits());
    await _golden(t, 'S1b', const PlansBillingScreen(), arrange: (t) async {
      await t.drag(find.byType(ListView).first, const Offset(0, -900));
    });
  });

  testWidgets('S1c', (t) async {
    seeker(SeekerMe.free(), seekerLimits());
    await _golden(t, 'S1c', const PlansBillingScreen(), arrange: (t) async {
      final link = find.byKey(const ValueKey('plus_coupon_link'));
      await t.scrollUntilVisible(link, 200, scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first);
      await settle(t);
      await t.tap(find.byKey(const ValueKey('plus_coupon_link')));
      await settle(t);
      await t.drag(find.byType(ListView).first, const Offset(0, 4000));
      await settle(t);
      Get.find<PlanController>().activePurchase.value = _status(PlanController.nothingToRestore);
    });
  });

  testWidgets('S1cv', (t) async {
    seeker(SeekerMe.free(), seekerLimits());
    await _golden(t, 'S1cv', const PlansBillingScreen(), arrange: (t) async {
      Get.find<PlanController>().activePurchase.value = _status('OtherAccount');
    });
  });

  testWidgets('S1d', (t) async {
    seeker(SeekerMe.free(), seekerLimits());
    await _golden(t, 'S1d', const PlansBillingScreen(), arrange: (t) async {
      Get.find<PlanController>().activePurchase.value = _status('Granted', endsAt: DateTime(2027, 1, 2));
    });
  });

  testWidgets('S2', (t) async {
    seeker(SeekerMe.plus(), seekerLimits(state: 'Plus', plansUsed: 7, eventsUsed: 2));
    await _golden(t, 'S2', const PlansBillingScreen());
  });

  testWidgets('S3', (t) async {
    seeker(SeekerMe.cancelled(), seekerLimits(state: 'Cancelled', plansUsed: 7, eventsUsed: 2));
    await _golden(t, 'S3', const PlansBillingScreen());
  });

  testWidgets('S4', (t) async {
    seeker(SeekerMe.ended(), seekerLimits(state: 'Ended', plansUsed: 4, plansLocked: 3, eventsUsed: 2, eventsLocked: 1));
    await _golden(t, 'S4', const PlansBillingScreen());
  });

  testWidgets('S5', (t) async {
    seeker(SeekerMe.grace(), seekerLimits(state: 'Grace', plansUsed: 7, eventsUsed: 2));
    await _golden(t, 'S5', const PlansBillingScreen());
  });

  testWidgets('S5b', (t) async {
    seeker(SeekerMe.onHold(), seekerLimits(state: 'OnHold'));
    await _golden(t, 'S5b', const PlansBillingScreen());
  });

  testWidgets('S5bv', (t) async {
    seeker(SeekerMe.onHold(paused: true), seekerLimits(state: 'OnHold'));
    await _golden(t, 'S5bv', const PlansBillingScreen());
  });

  testWidgets('S6e', (t) async {
    installSeeker(SeekerMe.plus());
    await _golden(t, 'S6e', const PlanHistoryScreen());
  });

  testWidgets('S6h', (t) async {
    final plans = installSeeker(SeekerMe.plus());
    plans.history.assignAll([
      PurchaseHistoryItem(id: 'h1', planName: 'Bakhli Plus', cycleMonths: 1, payableInr: 199, status: 'Granted', createdAt: DateTime(2026, 12, 2), grantedAt: null),
      PurchaseHistoryItem(id: 'h2', planName: 'Bakhli Plus', cycleMonths: 1, payableInr: 199, status: 'Granted', createdAt: DateTime(2026, 11, 2), grantedAt: null),
      PurchaseHistoryItem(id: 'h3', planName: 'Bakhli Plus', cycleMonths: 1, payableInr: 199, status: 'Refunded', createdAt: DateTime(2026, 10, 2), grantedAt: null),
    ]);
    await _golden(t, 'S6h', const PlanHistoryScreen());
  });

  testWidgets('S7', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 2));
    final j = sample('outing_card_owner_locked.json');
    final rough = Outing.parse({...j, 'title': 'Goa plan', 'when': {'mode': 'rough', 'months': 2}});
    final exact = Outing.parse({...j, 'title': 'Manali weekend'});
    await _golden(
        t,
        'S7',
        _trips([
          const LockedItemsBanner(),
          LockedOutingCard.of(rough, when: 'Within 2 months'),
          LockedOutingCard.of(exact, when: '20 – 22 Dec'),
        ]));
  });

  for (final (id, data, facts) in [
    ('S8', _limit(ItemKind.plan, 'Free'), const LimitFacts()),
    ('S9', _limit(ItemKind.plan, 'Plus', used: 10, limit: 10, up: false), const LimitFacts()),
    ('L1', _limit(ItemKind.plan, 'Cancelled', used: 10, limit: 10, up: false, endsAt: DateTime(2027, 1, 2)), const LimitFacts()),
    ('L1b', _limit(ItemKind.plan, 'Grace', used: 10, limit: 10, up: false), const LimitFacts()),
    ('S8e', _limit(ItemKind.event, 'Free', used: 2, limit: 2), const LimitFacts()),
    ('S9e', _limit(ItemKind.event, 'Plus', used: 6, limit: 6, up: false), const LimitFacts()),
    ('L2', _limit(ItemKind.plan, 'OnHold', used: 7), const LimitFacts()),
    ('L2p', _limit(ItemKind.plan, 'Free'), const LimitFacts(pending: true)),
  ]) {
    testWidgets(id, (t) async {
      await _golden(t, id, opener((c) => ItemLimitSheet.show(c, data, facts: facts, actions: RecordingActions())), arrange: openIt);
    });
  }

  testWidgets('L3', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 1));
    final o = Outing.parse(sample('outing_card_owner_locked.json'));
    await _golden(t, 'L3', _trips([LockedPageBanner(outing: o), LockedPageActions(outing: o)]));
  });

  testWidgets('L4', (t) async {
    final o = Outing.parse(sample('outing_card_visitor_read_only.json'));
    await _golden(t, 'L4', _trips([LockedPageBanner(outing: o)]));
  });

  testWidgets('L5', (t) async {
    await _golden(t, 'L5', const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: LockedChatBar(owner: false))));
  });

  testWidgets('L6', (t) async {
    installSeeker(SeekerMe.ended());
    installMe(seekerLimits(state: 'Ended', plansLocked: 3));
    final j = sample('outing_card_owner_locked.json');
    await _golden(t, 'L6', _trips([const PlanStateStrip(), const LockedItemsBanner(), LockedOutingCard.of(Outing.parse({...j, 'title': 'Goa plan'}), when: 'Within 2 months')]));
  });

  testWidgets('L7', (t) async {
    installMe(seekerLimits(state: 'Ended', plansLocked: 1, eventsLocked: 1));
    await _golden(t, 'L7', opener(LockedItemsSheet.show), arrange: openIt);
  });

  testWidgets('L8', (t) async {
    installSeeker(SeekerMe.ended());
    installMe(seekerLimits(state: 'Ended', plansLocked: 3));
    await _golden(t, 'L8', _trips([const PlusBanner(), const PlanStateStrip(), const LockedItemsBanner()]));
  });

  for (final (id, state, pending) in const [('L9', PlanCardState.onHold, false), ('L9p', PlanCardState.free, true)]) {
    testWidgets(id, (t) async {
      seedCatalog();
      final who = frame('6b');
      await _golden(t, id, CreateFrame(id, who.kind, draft: who.draft, gender: 'Female', state: state, pending: pending).screen());
    });
  }

  testWidgets('L10', (t) async {
    installMe(seekerLimits(joinOpen: 3));
    installSeeker(SeekerMe.free());
    await _golden(t, 'L10', opener((c) => PlusGate.show(c, PlusFeatures.joinRequests, data: const {'open': 3, 'max': 3, 'canUpgrade': true})), arrange: openIt);
  });

  testWidgets('L10b', (t) async {
    installMe(seekerLimits(state: 'Plus', joinOpen: 10));
    await _golden(t, 'L10b', opener((c) => PlusGate.show(c, PlusFeatures.joinRequests, data: const {'open': 10, 'max': 10, 'canUpgrade': false})), arrange: openIt);
  });

  testWidgets('L11', (t) async {
    installMe(seekerLimits());
    installSeeker(SeekerMe.free());
    await _golden(t, 'L11', opener((c) => PlusGate.show(c, PlusFeatures.newChats, data: sample('error_NewChatLimit.json')['data'] as Map<String, dynamic>)), arrange: openIt);
  });

  test('every frame has its own image (no two frames share the same bytes)', () {
    final dir = Directory('test/features/plan_limits/goldens');
    final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList();
    for (final id in _frames) {
      expect(files.any((f) => f.uri.pathSegments.last == '$id.png'), isTrue, reason: '$id has no golden');
    }
    final byHash = <String, List<String>>{};
    for (final f in files) {
      byHash.putIfAbsent(base64.encode(f.readAsBytesSync()), () => []).add(f.uri.pathSegments.last);
    }
    final same = byHash.values.where((ids) => ids.length > 1).toList();
    expect(same, isEmpty, reason: 'identical images: $same');
  });
}
