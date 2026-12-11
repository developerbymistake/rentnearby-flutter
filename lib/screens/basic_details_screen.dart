import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../config/app_routes.dart';
import '../config/basic_details_strings.dart';
import '../controllers/auth_controller.dart';
import '../design/design.dart';
import '../features/trip/widgets/hub/hub_art.dart';
import '../features/owner_core/onboarding/onboarding_exit.dart';
import '../features/social/a/onboarding/onboarding_controller.dart' show ProfileRules;
import '../features/social/a/onboarding/onboarding_steps.dart';
import '../features/social/a/social_strings_a.dart';
import '../features/social/shared/social_formats.dart';
import '../utils/app_toast.dart';
import '../utils/input_formatters.dart';

// New user after OTP: the account is made here (name, gender and birth month), then postLoginRoute.
class BasicDetailsScreen extends StatefulWidget {
  const BasicDetailsScreen({super.key, this.clock});

  final DateTime Function()? clock;

  static const Key birthKey = ValueKey('bd_birth');
  @override
  State<BasicDetailsScreen> createState() => _BasicDetailsScreenState();
}

class _BasicDetailsScreenState extends State<BasicDetailsScreen> {
  final _auth = Get.find<AuthController>();
  final _nameCtrl = TextEditingController();
  final _nameFocus = FocusNode();
  final _scroll = ScrollController();
  static final ListingTone _tone = ListingTone.indigo;
  bool _nameBad = false;
  String? _gender;
  int? _birthMonth;
  int? _birthYear;
  bool _created = false;
  bool _submitting = false;
  late final String _phone;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    final phone = args is Map ? args['phone'] : null;
    _phone = phone is String ? phone : '';
    if (_phone.isEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => Get.offAllNamed(AppRoutes.login));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nameFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // Before the account exists the only way out is back to login; after it, the menu offers Log out.
  void _leave() {
    if (_created || _submitting || _auth.isLoading.value) return;
    Get.offAllNamed(AppRoutes.login);
  }

  DateTime get _now => (widget.clock ?? DateTime.now)();

  bool get _underAge {
    final m = _birthMonth;
    final y = _birthYear;
    return m != null && y != null && !ProfileRules.isAdult(m, y, _now);
  }

  Future<void> _pickBirth() async {
    if (_created || _submitting) return;
    // The keyboard closes first: the sheet needs the whole height.
    _nameFocus.unfocus();
    final picked = await BirthSheet.pick(context, years: ProfileRules.birthYears(_now), month: _birthMonth, year: _birthYear);
    if (picked == null || !mounted) return;
    setState(() {
      _birthMonth = picked.$1;
      _birthYear = picked.$2;
    });
  }

  Future<void> _submit() async {
    if (_submitting || _auth.isLoading.value) return;
    _submitting = true;
    try {
      await _submitOnce();
    } finally {
      _submitting = false;
    }
  }

  Future<void> _submitOnce() async {
    FocusScope.of(context).unfocus();
    if (_created) {
      Get.offAllNamed(_auth.postLoginRoute);
      return;
    }
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _nameBad = true);
      AppToast.error(BasicDetailsStrings.nameRequired);
      return;
    }
    if (name.length > ProfileRules.nameMax) {
      setState(() => _nameBad = true);
      AppToast.error(BasicDetailsStrings.nameTooLong);
      return;
    }
    final gender = _gender;
    if (gender == null) {
      AppToast.error(BasicDetailsStrings.genderRequired);
      return;
    }
    final month = _birthMonth;
    final year = _birthYear;
    if (month == null || year == null) {
      AppToast.error(SocialStringsA.birthPrompt);
      return;
    }
    if (_underAge) {
      AppToast.error(SocialStringsA.adultsOnly);
      return;
    }
    final ok = await _auth.createOnboardingAccount(phone: _phone, name: name, gender: gender, birthMonth: month, birthYear: year);
    if (!ok || !mounted) return;
    setState(() => _created = true);
    Get.offAllNamed(_auth.postLoginRoute);
  }

  Widget _body() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OnbInputBox(
            label: BasicDetailsStrings.fullName,
            required: true,
            focusNode: _nameFocus,
            bad: _nameBad,
            locked: _created,
            child: TextFormField(
              key: const ValueKey('bd_name'),
              controller: _nameCtrl,
              focusNode: _nameFocus,
              readOnly: _created,
              textCapitalization: TextCapitalization.words,
              maxLength: ProfileRules.nameMax,
              inputFormatters: noEmojiInputFormatters,
              scrollPadding: OnbInputBox.fieldScrollPadding,
              style: _created ? OnbLook.valueStyle.copyWith(color: Ink3D.sub) : OnbLook.valueStyle,
              cursorColor: _tone.g2,
              decoration: OnbInputBox.decoration(BasicDetailsStrings.fullNameHint),
              onChanged: (_) {
                if (_nameBad) setState(() => _nameBad = false);
              },
              onFieldSubmitted: (_) => _submit(),
            ),
          ),
          const OnbLabel(SocialStringsA.gender, required: true),
          GenderRows(
            selected: _gender,
            onPick: (g) {
              if (!_created) setState(() => _gender = g);
            },
          ),
          const OnbLabel(SocialStringsA.birth, required: true, top: false),
          _birthCard(),
          Padding(
            padding: EdgeInsets.fromLTRB(DS.s(6), DS.s(7), DS.s(6), 0),
            child: Text(SocialStringsA.birthHelp, style: OnbLook.captionStyle),
          ),
        ],
      );

  Widget _birthCard() {
    final m = _birthMonth;
    final y = _birthYear;
    final text = m == null || y == null ? null : '${SocialFormats.monthName(m)} $y';
    final shown = text ?? SocialStringsA.birthPrompt;
    return Semantics(
      button: true,
      label: '${SocialStringsA.birth}, $shown',
      excludeSemantics: true,
      onTap: _pickBirth,
      child: ObPickCard(
        tapKey: BasicDetailsScreen.birthKey,
        label: shown,
        onTap: _pickBirth,
        icon: Icons.calendar_month_rounded,
        asking: text == null,
        child: Text(shown, maxLines: 1, overflow: TextOverflow.ellipsis, style: text == null ? OnbLook.valueStyle.copyWith(color: OnbLook.navy) : OnbLook.valueStyle),
      ),
    );
  }

  Widget _bottom() => ValueListenableBuilder<TextEditingValue>(
        valueListenable: _nameCtrl,
        builder: (_, v, _) {
          final name = v.text.trim();
          return Obx(() => OnbBottom(
          side: 18,
          label: BasicDetailsStrings.button,
              hint: !_created && _underAge ? SocialStringsA.adultsOnly : null,
              enabled: _created ||
                  (name.isNotEmpty && name.length <= ProfileRules.nameMax && _gender != null && _birthMonth != null && _birthYear != null && !_underAge),
              loading: _auth.isLoading.value,
          onTap: _submit,
        ),
      );
        },
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: OnbShell.hero(
        art: HubArt.travelingCouple,
        artHeight: 132,
        haloSize: 150,
        heroTop: 212,
        titleSize: 22,
        side: 18,
        holdForKeyboard: true,
        scroll: _scroll,
        segments: ObLook.travellerSegments,
        segment: ObLook.segBasic,
        title: BasicDetailsStrings.title,
        sub: BasicDetailsStrings.subtitle,
        onBack: _created ? null : _leave,
        onMenu: _created ? (r) => OnboardingExit.openMenu(context, isDraft: false, hasDraft: false, anchor: r) : null,
        body: _body(),
        footer: KeyedSubtree(key: const ValueKey('bd_footer'), child: _bottom()),
      ),
    );
  }
}
