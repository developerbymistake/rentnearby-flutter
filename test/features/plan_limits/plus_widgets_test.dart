import 'package:bakhli/features/plan_limits/item_limit_strings.dart';
import 'package:bakhli/features/plan_limits/plus_gate.dart';
import 'package:bakhli/features/social/shared/social_error_types.dart';
import 'package:bakhli/features/social/shared/widgets/plus_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../support/buddy_render.dart';
import '../../support/five_sizes.dart';
import 'plan_limits_kit.dart';

// PlusSheets / PlusBanner / PlusLockLine of plus_widgets.dart: PlusSheets now opens the one PlusGate sheet (RC-14, RC-15, RC-17).
void main() {
  useBuddyRenderScale();

  late RecordingActions actions;

  setUp(() {
    actions = RecordingActions();
    PlusGate.actions = actions;
  });

  tearDown(Get.reset);

  test('PlusSheets handles the three Plus refusals only', () {
    for (final t in [SocialErrorTypes.joinRequestLimit, SocialErrorTypes.newChatLimit, SocialErrorTypes.plusRequired]) {
      expect(PlusSheets.handles(t), isTrue, reason: t);
    }
    expect(PlusSheets.handles(SocialErrorTypes.awaitingReply), isFalse);
    expect(PlusSheets.handles(null), isFalse);
    expect(PlusSheets.featureFor(SocialErrorTypes.plusRequired, const {'feature': 'travelMode'}), PlusFeatures.travelMode);
    expect(PlusSheets.featureFor(SocialErrorTypes.plusRequired, const {}), PlusFeatures.womenOnly);
  });

  Widget host(Widget child) => Scaffold(body: SingleChildScrollView(child: child));

  testSevenSizes('the P1 banner fits and opens Plans & Billing', () {
    installSeeker(SeekerMe.free());
    installMe(seekerLimits());
    return host(const PlusBanner());
  }, check: (t, size, scale) async {
    await settle(t);
    expect(find.byKey(const ValueKey('plus_banner')), findsOneWidget);
    expect(find.text(PlusBannerStrings.title), findsOneWidget);
  });

  testWidgets('banner hides for Plus and when Plus is not on sale', (t) async {
    installSeeker(SeekerMe.plus());
    installMe(seekerLimits(state: 'Plus'));
    await pumpAt(t, host(const PlusBanner()));
    expect(find.byKey(const ValueKey('plus_banner')), findsNothing);
    Get.reset();
    installSeeker(SeekerMe.free());
    installMe(seekerLimits(canUpgrade: false));
    await pumpAt(t, host(const PlusBanner()));
    expect(find.byKey(const ValueKey('plus_banner')), findsNothing);
  });

  for (final paused in [false, true]) {
    testWidgets('V2-SUB-11: banner hides while Plus is ${paused ? 'paused' : 'on hold'} (server canUpgrade stays true)', (t) async {
      installSeeker(SeekerMe.onHold(paused: paused));
      installMe(seekerLimits(state: 'OnHold'));
      expect(seekerLimits(state: 'OnHold').canUpgrade, isTrue);
      await pumpAt(t, host(const PlusBanner()));
      expect(find.byKey(const ValueKey('plus_banner')), findsNothing);
      expect(find.text(PlusBannerStrings.title), findsNothing);
    });

    testWidgets('V2-SUB-11: L11 new-chat sheet ${paused ? 'paused says Resume' : 'on hold says Fix payment'} and opens Google Play', (t) async {
      installSeeker(SeekerMe.onHold(paused: paused));
      installMe(seekerLimits(state: 'OnHold'));
      await pumpAt(t, opener((c) => PlusGate.show(c, PlusFeatures.newChats, data: sample('error_NewChatLimit.json')['data'] as Map<String, dynamic>)));
      await openIt(t);
      expect(find.textContaining(paused ? ItemLimitStrings.chatsPaused : ItemLimitStrings.chatsOnHold), findsOneWidget);
      expect(find.text(ItemLimitStrings.getPlus), findsNothing);
      await t.tap(find.text(paused ? ItemLimitStrings.resumeInPlay : ItemLimitStrings.fixPayment));
      await settle(t);
      expect(actions.calls, ['play']);
    });
  }

  testWidgets('lock line has See Plus only when Plus is on sale', (t) async {
    installMe(seekerLimits());
    await pumpAt(t, host(const PlusLockLine(text: 'Near me is a Plus filter', from: 'filter')));
    expect(find.byKey(const ValueKey('plus_lock_see_plus')), findsOneWidget);
    Get.reset();
    installMe(seekerLimits(canUpgrade: false));
    await pumpAt(t, host(const PlusLockLine(text: 'Near me is a Plus filter', from: 'filter')));
    expect(find.byKey(const ValueKey('plus_lock_see_plus')), findsNothing);
  });

  testWidgets('V-SUB-05: paused in Google Play: Travel mode sheet says resume and opens Google Play', (t) async {
    installSeeker(SeekerMe.onHold(paused: true));
    installMe(seekerLimits(state: 'OnHold'));
    await pumpAt(t, opener((c) => PlusGate.show(c, PlusFeatures.travelMode)));
    await openIt(t);
    expect(find.text('${ItemLimitStrings.featureLine(PlusFeatures.travelMode)} ${ItemLimitStrings.resumeToUse}'), findsOneWidget);
    expect(find.text(ItemLimitStrings.fixPayment), findsNothing);
    await t.tap(find.text(ItemLimitStrings.resumeInPlay));
    await settle(t);
    expect(actions.calls, ['play']);
  });

  testWidgets('V-SUB-05: paused: the 4th join request sheet says resume, on hold says fix payment', (t) async {
    installSeeker(SeekerMe.onHold(paused: true));
    installMe(seekerLimits(state: 'OnHold', joinOpen: 3));
    await pumpAt(t, opener((c) => PlusGate.show(c, PlusFeatures.joinRequests)));
    await openIt(t);
    expect(find.text(ItemLimitStrings.joinPaused(3)), findsOneWidget);
    expect(find.text(ItemLimitStrings.resumeInPlay), findsOneWidget);
    Get.reset();
    installSeeker(SeekerMe.onHold());
    installMe(seekerLimits(state: 'OnHold', joinOpen: 3));
    await pumpAt(t, opener((c) => PlusGate.show(c, PlusFeatures.joinRequests)));
    await openIt(t);
    expect(find.text(ItemLimitStrings.joinOnHold(3)), findsOneWidget);
    expect(find.text(ItemLimitStrings.fixPayment), findsOneWidget);
  });

  testWidgets('the chat caller keeps its own title and line (C4b free message)', (t) async {
    installMe(seekerLimits());
    await pumpAt(t, opener((c) => PlusSheets.limitReached(c, errorType: 'FreeMessageUsed', title: 'You sent your free message', line: 'Get Plus to keep chatting.')));
    await openIt(t);
    expect(find.byKey(const ValueKey('plus_sheet_groupChat')), findsOneWidget);
    expect(find.text('You sent your free message'), findsOneWidget);
    expect(find.text('Get Plus to keep chatting.'), findsOneWidget);
    await t.tap(find.text(ItemLimitStrings.notNow));
    await settle(t);
    expect(find.byKey(const ValueKey('plus_sheet_groupChat')), findsNothing);
    expect(actions.calls, isEmpty);
  });
}
