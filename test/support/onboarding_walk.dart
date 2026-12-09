import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/features/social/a/social_strings_a.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Drives the 2-step traveller OnboardingScreen (You, Your profile) to the Finish button, and the new-user BasicDetailsScreen.
abstract final class OnboardingWalk {
  static const Key basicNameKey = ValueKey('bd_name');

  static OnboardingController controllerOf(WidgetTester t) {
    final you = find.byType(OnboardingStepYou);
    if (you.evaluate().isNotEmpty) return t.widget<OnboardingStepYou>(you).c;
    return t.widget<OnboardingStepAbout>(find.byType(OnboardingStepAbout)).c;
  }

  static Future<void> _pump(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  static Future<void> _next(WidgetTester t) async {
    await t.tap(find.byKey(OnbBottom.buttonKey), warnIfMissed: false);
    await _pump(t);
  }

  static Future<void> toFinish(WidgetTester t) async {
    final c = controllerOf(t);
    c.gender.value = SocialStringsA.male;
    c.birthMonth.value = 1;
    c.birthYear.value = DateTime.now().year - ProfileRules.adultYears;
    c.setLanguages(['Hindi', 'English']);
    await _pump(t);
    await _next(t);
    c.about.value = 'Weekend trekker. Happy to share a cab.';
    await _pump(t);
  }

  static Finder get finish => find.byKey(OnbBottom.buttonKey);

  // BasicDetailsScreen: types the full name; Get Started is [finish] (shared bottom button key).
  static Future<void> basicName(WidgetTester t, String name) async {
    await t.enterText(find.byKey(basicNameKey), name);
    await _pump(t);
  }
}
