import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_controller.dart';
import 'package:bakhli/features/social/a/onboarding/onboarding_steps.dart';
import 'package:bakhli/screens/basic_details_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Helpers of the new-user BasicDetailsScreen and the one-page traveller OnboardingScreen (Home city + photos).
abstract final class OnboardingWalk {
  static const Key basicNameKey = ValueKey('bd_name');

  static OnboardingController controllerOf(WidgetTester t) => t.widget<ObHomeCity>(find.byType(ObHomeCity)).c;

  static Future<void> _pump(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  static Finder get finish => find.byKey(OnbBottom.buttonKey);

  // BasicDetailsScreen: opens the real birth sheet and takes what it offers (January of the newest, adult, year).
  static Future<void> pickBirth(WidgetTester t) async {
    final card = find.byKey(BasicDetailsScreen.birthKey);
    await t.ensureVisible(card);
    await t.pump();
    await t.tap(card);
    await _pump(t);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.byKey(BirthSheet.doneKey));
    await _pump(t);
    await t.pump(const Duration(milliseconds: 400));
  }

  // BasicDetailsScreen: types the full name, picks a gender and a birth month; Get Started is [finish] (shared bottom button key).
  static Future<void> basicName(WidgetTester t, String name, {String? gender = 'Male', bool birth = true}) async {
    await t.enterText(find.byKey(basicNameKey), name);
    if (gender != null) t.widget<GenderRows>(find.byType(GenderRows)).onPick(gender);
    await _pump(t);
    if (birth) await pickBirth(t);
  }
}
