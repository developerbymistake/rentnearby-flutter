import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:pinput/pinput.dart';
import '../config/app_routes.dart';
import '../config/error_messages.dart';
import '../controllers/auth_controller.dart';
import '../design/design.dart';
import '../design/extra/ext_auth.dart';
import '../features/trip/widgets/hub/hub_art.dart';
import '../utils/app_toast.dart';
import 'privacy_policy_screen.dart';
import 'terms_of_service_screen.dart';

/// Mock O2 (number), O2b (confirm), O3 (code + timer), O3d (Resend OTP), O3b (wrong code), O3c (locked).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _otpFocus = FocusNode();
  final _phoneFocus = FocusNode();
  static final ListingTone _tone = ListingTone.indigo;
  bool _phoneBad = false;
  final _auth = Get.find<AuthController>();
  final _left = ValueNotifier<int>(0);
  Timer? _timer;

  bool _otpSent = false;
  bool _agreed = false;
  String _phone = '';
  int _attempts = 0;
  int _resends = 0;
  static const int _maxAttempts = 3;
  static const int _maxResends = 1;

  /// Equal to the server resend cooldown (`AuthHandlers.OtpResendCooldown`, 60 s).
  static const int resendSeconds = 60;
  static const Key timerKey = ValueKey('otp_timer');
  static const Key resendKey = ValueKey('otp_resend');

  late PinTheme _defaultTheme;
  late PinTheme _focusedTheme;
  late PinTheme _submittedTheme;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final w = AuthPins.boxSize(context);
    final box = PinTheme(
      width: w,
      height: w * 62 / 60,
      textStyle: Ink3D.text(24, FontWeight.w700, Ink3D.title),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18), boxShadow: OnbLook.fieldShadow),
    );
    _defaultTheme = box;
    _focusedTheme = box.copyWith(
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18), border: Border.all(color: OnbLook.royal, width: DS.s(2)), boxShadow: OnbLook.focusGlow),
    );
    _submittedTheme = box.copyWith(
      textStyle: Ink3D.text(24, FontWeight.w700, Colors.white),
      decoration: BoxDecoration(gradient: OnbLook.fill, borderRadius: DS.circular(18)),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _left.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _otpFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  void _startTimer(int seconds) {
    _timer?.cancel();
    _left.value = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final next = _left.value - 1;
      _left.value = next < 0 ? 0 : next;
      if (next <= 0) t.cancel();
    });
  }

  void _toPhone() {
    _timer?.cancel();
    _left.value = 0;
    setState(() {
      _otpSent = false;
      _otpCtrl.clear();
      _attempts = 0;
    });
  }

  Future<void> _sendOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length != 10) {
      setState(() => _phoneBad = true);
      AppToast.error('Enter a valid 10-digit number');
      return;
    }
    if (!_agreed) {
      AppToast.warning('Please agree to the Terms of Service and Privacy Policy');
      return;
    }
    FocusScope.of(context).unfocus();

    final confirmed = await _showConfirmDialog(phone);
    if (confirmed != true || !mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final ok = await _auth.sendLoginOtp(phone);
    if (!mounted) return;
    // A cooldown refusal means a code went to this number less than a minute ago and is still valid.
    final wait = _auth.otpWaitSeconds;
    if (!ok && wait == null) return;
    setState(() {
      _phone = phone;
      _otpSent = true;
      _attempts = 0;
      _resends = 0;
      _otpCtrl.clear();
    });
    _startTimer(ok ? resendSeconds : wait!);
    WidgetsBinding.instance.addPostFrameCallback((_) => _otpFocus.requestFocus());
  }

  Future<void> _resendOtp() async {
    if (_resends >= _maxResends) {
      AppToast.warning('Maximum resends reached. Please use a different number.');
      return;
    }
    if (_left.value > 0) return;
    _otpCtrl.clear();
    final ok = await _auth.sendLoginOtp(_phone);
    if (!mounted) return;
    if (ok) {
      setState(() => _resends++);
      _startTimer(resendSeconds);
      _otpFocus.requestFocus();
      return;
    }
    final wait = _auth.otpWaitSeconds;
    if (wait != null) {
      AppToast.warning(_auth.otpWaitMessage ?? 'Please wait before asking for a new code.');
      _startTimer(wait);
    }
  }

  Future<void> _verifyOtp(String otp) async {
    if (otp.length != 4) return;
    FocusScope.of(context).unfocus();

    final result = await _auth.verifyLoginOtp(_phone, otp);
    if (!mounted) return;

    if (result == null) return;

    if (result == 'onboarding') {
      Get.toNamed(AppRoutes.basicDetails, arguments: {'phone': _phone});
      return;
    }

    setState(() {
      if (!_auth.otpFailureNotCounted) _attempts++;
      _otpCtrl.clear();
    });
    AppToast.error(result);
    if (_attempts >= _maxAttempts) {
      _showMaxAttemptsDialog();
    } else {
      _otpFocus.requestFocus();
    }
  }

  void _showMaxAttemptsDialog() {
    Dialog3D.show<void>(
      context,
      barrierDismissible: false,
      builder: (_) => Dialog3D(
        tone: ListingTone.indigo,
        art: ListingArt.key,
        artInside: true,
        artSize: 86,
        titleSize: 20,
        title: 'Too Many Attempts',
        body: ErrorMessages.limitLine(null),
        primaryLabel: 'Go Back',
        onPrimary: () {
          Navigator.pop(context);
          _toPhone();
        },
      ),
    );
  }

  Future<bool?> _showConfirmDialog(String phone) => Dialog3D.show<bool>(
        context,
        builder: (dialogContext) => Dialog3D(
          tone: _tone,
          art: ListingArt.speechBalloon,
          title: 'Confirm your number',
          body: 'We will send an OTP via WhatsApp to',
          content: AuthDialogNumber(tone: _tone, text: '+91 $phone'),
          secondaryLabel: 'Edit',
          onSecondary: () => Navigator.pop(dialogContext, false),
          primaryLabel: 'Confirm',
          onPrimary: () {
            FocusScope.of(dialogContext).unfocus();
            _auth.isLoading.value = true;
            Navigator.pop(dialogContext, true);
          },
        ),
      );

  void _openLegal(Widget page) => Navigator.of(context).push(GetPageRoute<void>(
        page: () => page,
        customTransition: TemplateTransition(),
        transitionDuration: templateTransitionDuration,
      ));

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_otpSent,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _otpSent && !_auth.isLoading.value) _toPhone();
      },
      child: _otpSent ? _buildOtp() : _buildPhone(),
    );
  }

  Widget _buildPhone() {
    return OnbShell.hero(
      key: const ValueKey('phone'),
      art: HubArt.travelingCouple,
      title: "What's your number?",
      sub: "We'll send a code on WhatsApp to this number",
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OnbInputBox(
            look: OnbBoxLook.raised,
            focusNode: _phoneFocus,
            bad: _phoneBad,
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.only(right: DS.s(14)),
                  margin: EdgeInsets.only(right: DS.s(14)),
                  decoration: BoxDecoration(border: Border(right: BorderSide(color: OnbLook.tintLine, width: DS.s(1.5)))),
                  child: Text('+91', style: OnbLook.valueStyle),
                ),
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('login_phone'),
                    controller: _phoneCtrl,
                    focusNode: _phoneFocus,
                    keyboardType: TextInputType.phone,
                    maxLength: 10,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    scrollPadding: OnbInputBox.fieldScrollPadding,
                    style: OnbLook.valueStyle,
                    cursorColor: OnbLook.royal,
                    decoration: OnbInputBox.decoration('Mobile number'),
                    onChanged: (v) {
                      if (_phoneBad) setState(() => _phoneBad = false);
                      if (v.length == 10) FocusManager.instance.primaryFocus?.unfocus();
                    },
                    onFieldSubmitted: (_) => _sendOtp(),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(DS.s(2), DS.s(16), DS.s(2), 0),
            child: AuthAgreeRow(
              tone: _tone,
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v),
              onTerms: () => _openLegal(const TermsOfServiceScreen()),
              onPrivacy: () => _openLegal(const PrivacyPolicyScreen()),
            ),
          ),
        ],
      ),
      footer: Obx(() => OnbBottom(
            label: 'Send OTP',
            enabled: !_auth.isLoading.value && _agreed,
            loading: _auth.isLoading.value,
            onTap: _sendOtp,
          )),
    );
  }

  // Only the timer line rebuilds each second; the link shows at 0:00 and is gone after the one resend.
  Widget _resendLine() => ValueListenableBuilder<int>(
        valueListenable: _left,
        builder: (_, left, _) {
          if (left > 0) {
            final sec = (left % 60).toString().padLeft(2, '0');
            return Padding(
              padding: EdgeInsets.only(top: DS.gv(18)),
              child: Text.rich(
                key: timerKey,
                TextSpan(
                  text: 'Resend code in ',
                  style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0),
                  children: [TextSpan(text: '${left ~/ 60}:$sec', style: Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0))],
                ),
                textAlign: TextAlign.center,
              ),
            );
          }
          if (_resends >= _maxResends) return const SizedBox.shrink();
          return Padding(
            padding: EdgeInsets.only(top: DS.gv(12)),
            child: Obx(() => AuthTextLink(
                  key: resendKey,
                  tone: _tone,
                  label: 'Resend OTP',
                  onTap: _auth.isLoading.value ? null : _resendOtp,
                )),
          );
        },
      );

  Widget _buildOtp() {
    return OnbShell.hero(
      key: const ValueKey('otp'),
      art: HubArt.travelingCouple,
      title: 'Enter verification code',
      sub: 'Sent on WhatsApp to +91 $_phone',
      onBack: () {
        if (!_auth.isLoading.value) _toPhone();
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Pinput(
              controller: _otpCtrl,
              focusNode: _otpFocus,
              length: 4,
              separatorBuilder: (_) => Gap.h(12),
              defaultPinTheme: _defaultTheme,
              focusedPinTheme: _focusedTheme,
              submittedPinTheme: _submittedTheme,
              cursor: AuthPins.cursor(_tone),
              hapticFeedbackType: HapticFeedbackType.lightImpact,
              autofillHints: const [AutofillHints.oneTimeCode],
              scrollPadding: OnbInputBox.fieldScrollPadding,
              onCompleted: _verifyOtp,
            ),
          ),
          _resendLine(),
        ],
      ),
      footer: Obx(() => OnbBottom(
            label: 'Verify',
            enabled: !_auth.isLoading.value,
            loading: _auth.isLoading.value,
            onTap: () => _verifyOtp(_otpCtrl.text),
          )),
    );
  }
}
