import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/tab_config_controller.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_auth.dart';
import 'package:bakhli/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';

import '../features/outings/requests/requests_test_kit.dart' show drainToasts, forgetToasts, pumpToast;
import '../features/social/shared/social_test_support.dart';
import '../support/buddy_render.dart';
import '../support/page_keyboard_probe.dart';

// Mock O2, O2b, O3 (timer), O3d (Resend OTP), O3b (wrong code), O3c (locked) on the real LoginScreen.
class _Auth extends AuthController {
  final List<bool> sends = [];
  int? waitOnNext;
  String verifyResult = 'Incorrect OTP. Please check and try again.';

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<bool> sendLoginOtp(String phone) async {
    isLoading.value = false;
    final wait = waitOnNext;
    waitOnNext = null;
    otpWaitSeconds = wait;
    otpWaitMessage = wait == null ? null : 'Please wait before asking for a new code.';
    sends.add(wait == null);
    return wait == null;
  }

  bool notCounted = false;

  @override
  Future<String?> verifyLoginOtp(String phone, String otp) async {
    otpFailureNotCounted = notCounted;
    return verifyResult;
  }
}

class _Tabs extends TabConfigController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

late _Auth _auth;

Future<void> _open(WidgetTester t, {Size size = pageProbeSize, double scale = pageProbeTextScale}) async {
  Get.put<TabConfigController>(_Tabs());
  _auth = Get.put<AuthController>(_Auth()) as _Auth;
  await pumpSocial(t, const LoginScreen(), size: size, textScale: scale);
}

Future<void> _tapText(WidgetTester t, String text) async {
  final f = find.text(text).last;
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pump();
  await t.pump(const Duration(milliseconds: 400));
}

Future<void> _toOtp(WidgetTester t) async {
  await t.enterText(find.byKey(const ValueKey('login_phone')), '9876543210');
  await t.tap(find.bySemanticsLabel('I agree to the Terms of Service and Privacy Policy'));
  await t.pump();
  await _tapText(t, 'Send OTP');
  await _tapText(t, 'Confirm');
  await t.pump(const Duration(milliseconds: 100));
}

String _timer(WidgetTester t) {
  final w = t.widget<Text>(find.byKey(const ValueKey('otp_timer')));
  return w.textSpan!.toPlainText();
}

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(() {
    Get.reset();
    forgetToasts();
  });
  tearDown(Get.reset);

  testWidgets('O2: question, +91 box, consent under the number, no bar and no back', (t) async {
    await _open(t);
    expect(find.text("What's your number?"), findsOneWidget);
    expect(find.text("We'll send a code on WhatsApp to this number"), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);
    expect(find.byType(OnbProgressBar), findsNothing);
    expect(find.byKey(OnbHeader.backKey), findsNothing);
    expect(t.widget<OnbPrimaryButton>(find.byKey(OnbBottom.buttonKey)).enabled, isFalse, reason: 'grey until the box is ticked');
    final agree = t.getRect(find.byType(AuthAgreeRow));
    expect(agree.top, greaterThanOrEqualTo(t.getRect(find.byKey(const ValueKey('login_phone'))).bottom));
    expect(agree.bottom, lessThanOrEqualTo(t.getRect(find.byKey(OnbBottom.buttonKey)).top));
    expect(t.takeException(), isNull);
  });

  testWidgets('O2: a short number gives the real toast and no send', (t) async {
    await _open(t);
    await t.enterText(find.byKey(const ValueKey('login_phone')), '98765');
    await t.tap(find.bySemanticsLabel('I agree to the Terms of Service and Privacy Policy'));
    await t.pump();
    await _tapText(t, 'Send OTP');
    await pumpToast(t);
    expect(find.text('Enter a valid 10-digit number'), findsOneWidget);
    expect(find.text('Confirm your number'), findsNothing);
    expect(_auth.sends, isEmpty);
    await drainToasts(t);
  });

  testWidgets('O2b -> O3: confirm dialog, then the code screen with a 60 s timer and no resend link', (t) async {
    await _open(t);
    await t.enterText(find.byKey(const ValueKey('login_phone')), '9876543210');
    await t.tap(find.bySemanticsLabel('I agree to the Terms of Service and Privacy Policy'));
    await t.pump();
    await _tapText(t, 'Send OTP');
    expect(find.text('Confirm your number'), findsOneWidget);
    await _tapText(t, 'Confirm');
    expect(find.text('Enter verification code'), findsOneWidget);
    expect(find.text('Sent on WhatsApp to +91 9876543210'), findsOneWidget);
    expect(_timer(t), startsWith('Resend code in 1:00'));
    expect(find.text('Resend OTP'), findsNothing);
    await t.pump(const Duration(seconds: 18));
    expect(_timer(t), 'Resend code in 0:42');
    expect(find.byKey(OnbHeader.backKey), findsOneWidget);
    await drain(t);
  });

  testWidgets('O3d: at 0:00 the link appears; one resend restarts the timer; after it the link is gone for good', (t) async {
    await _open(t);
    await _toOtp(t);
    await t.pump(const Duration(seconds: 61));
    expect(find.byKey(const ValueKey('otp_timer')), findsNothing);
    expect(find.text('Resend OTP'), findsOneWidget);
    await _tapText(t, 'Resend OTP');
    expect(_auth.sends, [true, true]);
    expect(_timer(t), startsWith('Resend code in 1:00'));
    await t.pump(const Duration(seconds: 61));
    expect(find.text('Resend OTP'), findsNothing);
    expect(find.byKey(const ValueKey('otp_timer')), findsNothing);
  });

  testWidgets('cooldown 429: the timer is seeded from Retry-After and the code screen opens (code still valid)', (t) async {
    await _open(t);
    _auth.waitOnNext = 38;
    await _toOtp(t);
    expect(find.text('Enter verification code'), findsOneWidget);
    expect(_timer(t), 'Resend code in 0:38');
    await drain(t);
  });

  testWidgets('O3b/O3c: wrong code twice = toast and cleared boxes; third = Too Many Attempts, Go Back to the number', (t) async {
    await _open(t);
    await _toOtp(t);
    for (var i = 0; i < 2; i++) {
      await t.enterText(find.byType(Pinput), '1234');
      await pumpToast(t);
      expect(find.text('Incorrect OTP. Please check and try again.'), findsWidgets);
      expect(t.widget<Pinput>(find.byType(Pinput)).controller!.text, isEmpty, reason: 'the boxes are cleared after a wrong code');
      expect(find.text('Too Many Attempts'), findsNothing);
      await drainToasts(t);
    }
    await t.enterText(find.byType(Pinput), '1234');
    await pumpToast(t);
    expect(find.text('Incorrect OTP. Please check and try again.'), findsWidgets);
    expect(find.text('Too Many Attempts'), findsOneWidget);
    expect(find.text('Limit reached. Try again later.'), findsOneWidget);
    await _tapText(t, 'Go Back');
    expect(find.text("What's your number?"), findsOneWidget);
    await drainToasts(t);
  });

  testWidgets('a failure that is not a wrong code never locks the number', (t) async {
    await _open(t);
    await _toOtp(t);
    _auth
      ..notCounted = true
      ..verifyResult = 'Could not verify the code. Try again.';
    for (var i = 0; i < 3; i++) {
      await t.enterText(find.byType(Pinput), '1234');
      await pumpToast(t);
      expect(find.text('Too Many Attempts'), findsNothing);
      await drainToasts(t);
    }
    expect(find.byType(Pinput), findsOneWidget);
  });

  testWidgets('O2 keyboard, every frame: top fixed, only Send OTP rides, caret visible (320x568, 1.3)', (t) async {
    await _open(t);
    await probePageKeyboardFrames(t, cta: find.byKey(OnbBottom.buttonKey), field: find.byKey(const ValueKey('login_phone')));
  });

  testWidgets('O3 keyboard, every frame: top fixed, only Verify rides (320x568, 1.3)', (t) async {
    await _open(t);
    await _toOtp(t);
    await probePageKeyboardFrames(t, header: find.byKey(OnbHeader.backKey), cta: find.byKey(OnbBottom.buttonKey));
    await t.pump(const Duration(seconds: 61));
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(600, 960)]) {
    testWidgets('no overflow on number and code at ${size.width.toInt()}x${size.height.toInt()} text 1.3', (t) async {
      await _open(t, size: size);
      expect(t.takeException(), isNull);
      await _toOtp(t);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 61));
    });
  }
}
