import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../utils/input_formatters.dart';
import '../../shared/social_formats.dart';
import '../edit/home_city_sheet.dart';
import '../profile/profile_strings.dart';
import '../social_strings_a.dart';
import 'onboarding_controller.dart';
import 'onboarding_languages.dart';

abstract final class ObLook {
  static const int travellerSegments = 5;
  static const int segBasic = 0;
  static const int segRole = 1;
  static const int segYou = 2;
  static const int segProfile = 3;
  static const int segPhotos = 4;

  static const Color rowLine = Color(0xFFEEF1FB);
  static const Color rowOn = Color(0xFFF4F8FF);
  static const Color artDisc = Color(0xFFF1F5FF);
  static const Color radioLine = Color(0xFFCBD5F5);
  static const Color photoDisc = Color(0xFFEFF6FF);
  static const Color bad = Color(0xFFB83A40);
  static const Color grabber = Color(0xFFD5DBEE);
  static const Color band = Color(0xFFEFF5FF);
  static const Color wheelNear = Color(0xFF6B7490);
  static const Color wheelFar = Color(0xFFB6BCD0);
  static const Color photoShadow = Color(0x4D1E3A8A);
}

/// The white tap card of the onboarding fields (home city, birth, languages): pale edge, or royal while it asks for an answer.
class ObPickCard extends StatelessWidget {
  const ObPickCard({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.tapKey,
    this.icon,
    this.asking = false,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final Key? tapKey;
  final IconData? icon;
  final bool asking;

  @override
  Widget build(BuildContext context) => Tap3D(
    tapKey: tapKey,
    onTap: onTap,
    label: label,
    exclude: true,
    child: Container(
      constraints: BoxConstraints(minHeight: DS.s(58)),
      padding: DS.sym(h: 16, v: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: DS.circular(20),
        boxShadow: OnbLook.fieldShadow,
      ),
      // Drawn over the card: the edge adds no height, so the box below stays clear of Next with the keyboard open.
      foregroundDecoration: BoxDecoration(
        borderRadius: DS.circular(20),
        border: Border.all(
          color: asking ? OnbLook.royal : ObLook.radioLine,
          width: DS.s(2),
        ),
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: DS.s(24), color: OnbLook.navy),
            Gap.h(12),
          ],
          Expanded(child: child),
          Gap.h(10),
          Icon(Icons.expand_more_rounded, size: DS.s(22), color: OnbLook.navy),
        ],
      ),
    ),
  );
}

class GenderRows extends StatelessWidget {
  const GenderRows({super.key, required this.selected, required this.onPick});

  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final g in SocialStringsA.genders) Padding(padding: EdgeInsets.only(bottom: DS.s(10)), child: _row(g))],
      );

  Widget _row(String g) {
    final on = g == selected;
    return Tap3D(
      tapKey: ValueKey('ob_gender_$g'),
      onTap: () => onPick(g),
      label: g,
      selected: on,
      exclude: true,
      child: Container(
        padding: DS.sym(h: 14, v: 10),
        decoration: BoxDecoration(
          color: on ? ObLook.rowOn : Colors.white,
          borderRadius: DS.circular(20),
          border: Border.all(color: on ? OnbLook.royal : ObLook.rowLine, width: DS.s(2)),
          boxShadow: on ? OnbLook.focusGlow : null,
        ),
        child: Row(
          children: [
            Expanded(child: Text(g, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
            Gap.h(10),
            Container(
              width: DS.s(26),
              height: DS.s(26),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: on ? OnbLook.fill : null,
                border: on ? null : Border.all(color: ObLook.radioLine, width: DS.s(2)),
              ),
              child: on ? Icon(Icons.check_rounded, size: DS.s(16), color: Colors.white) : null,
            ),
          ],
        ),
      ),
    );
  }
}

class BirthSheet extends StatefulWidget {
  const BirthSheet({super.key, required this.years, this.month, this.year});

  /// Newest first.
  final List<int> years;
  final int? month;
  final int? year;

  static const Key monthWheelKey = ValueKey('ob_month_wheel');
  static const Key yearWheelKey = ValueKey('ob_year_wheel');
  static const Key doneKey = ValueKey('ob_birth_done');

  static Future<(int, int)?> pick(BuildContext context, {required List<int> years, int? month, int? year}) => AppSheet.show<(int, int)>(
        context,
        backgroundColor: Colors.transparent,
        barrierColor: DesignColors.scrim,
        elevation: 0,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => BirthSheet(years: years, month: month, year: year),
      );

  @override
  State<BirthSheet> createState() => _BirthSheetState();
}

class _BirthSheetState extends State<BirthSheet> {
  late final List<int> _years = widget.years.reversed.toList();
  late int _month = (widget.month ?? 1) - 1;
  late int _year = _startYear();
  late final FixedExtentScrollController _mc = FixedExtentScrollController(initialItem: _month);
  late final FixedExtentScrollController _yc = FixedExtentScrollController(initialItem: _year);

  int _startYear() {
    final i = _years.indexOf(widget.year ?? -1);
    return i < 0 ? _years.length - 1 : i;
  }

  @override
  void dispose() {
    _mc.dispose();
    _yc.dispose();
    super.dispose();
  }

  void _go(FixedExtentScrollController c, int i) => c.animateToItem(i, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);

  Widget _wheel({
    required Key key,
    required String name,
    required FixedExtentScrollController c,
    required int count,
    required int current,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
  }) {
    TextStyle style(int away) => away == 0
        ? Ink3D.text(19, FontWeight.w700, OnbLook.navy, letterSpacing: 0)
        : away == 1
            ? Ink3D.text(16, FontWeight.w400, ObLook.wheelNear, letterSpacing: 0)
            : Ink3D.text(14, FontWeight.w400, ObLook.wheelFar, letterSpacing: 0);
    return Expanded(
      child: Semantics(
        container: true,
        label: name,
        value: label(current),
        increasedValue: current < count - 1 ? label(current + 1) : null,
        decreasedValue: current > 0 ? label(current - 1) : null,
        onIncrease: current < count - 1 ? () => _go(c, current + 1) : null,
        onDecrease: current > 0 ? () => _go(c, current - 1) : null,
        child: ExcludeSemantics(
          child: ListWheelScrollView.useDelegate(
            key: key,
            controller: c,
            itemExtent: DS.s(46),
            perspective: 0.0001,
            diameterRatio: 100,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: (i) {
              HapticFeedback.selectionClick();
              onChanged(i);
            },
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: count,
              builder: (_, i) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _go(c, i),
                child: Center(child: Text(label(i), maxLines: 1, style: style((i - current).abs()))),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wheels = math.max(DS.s(138), math.min(DS.s(230), AppSheet.closedRoom(context) - DS.s(170)));
    final radius = Radius.circular(DS.radius(32));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: radius, topRight: radius),
        child: Padding(
          padding: EdgeInsets.fromLTRB(DS.s(22), DS.s(12), DS.s(22), DS.s(14) + MediaQuery.viewPaddingOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: DS.s(44),
                  height: DS.s(5),
                  decoration: BoxDecoration(color: ObLook.grabber, borderRadius: DS.circular(3)),
                ),
              ),
              Gap.v(14),
              Semantics(
                header: true,
                child: Text(SocialStringsA.birth, textAlign: TextAlign.center, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              ),
              Gap.v(16),
              SizedBox(
                height: wheels,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: DS.s(46),
                      decoration: BoxDecoration(color: ObLook.band, borderRadius: DS.circular(16), border: Border.all(color: OnbLook.royal, width: DS.s(2))),
                    ),
                    Row(
                      children: [
                        _wheel(
                          key: BirthSheet.monthWheelKey,
                          name: SocialStringsA.month,
                          c: _mc,
                          count: 12,
                          current: _month,
                          label: (i) => SocialFormats.monthName(i + 1),
                          onChanged: (i) => setState(() => _month = i),
                        ),
                        _wheel(
                          key: BirthSheet.yearWheelKey,
                          name: SocialStringsA.year,
                          c: _yc,
                          count: _years.length,
                          current: _year,
                          label: (i) => '${_years[i]}',
                          onChanged: (i) => setState(() => _year = i),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Gap.v(14),
              OnbPrimaryButton(
                key: BirthSheet.doneKey,
                label: ProfileStrings.done,
                onTap: () => Navigator.of(context).pop((_month + 1, _years[_year])),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class OnboardingStepYou extends StatelessWidget {
  const OnboardingStepYou({super.key, required this.c});

  static const Key birthKey = ValueKey('ob_birth');
  static const Key languagesKey = ValueKey('ob_languages');
  static const Key languagesCounterKey = ValueKey('ob_languages_counter');

  final OnboardingController c;

  Future<void> _pickBirth(BuildContext context) async {
    final picked = await BirthSheet.pick(context, years: c.years, month: c.birthMonth.value, year: c.birthYear.value);
    if (picked == null) return;
    c.birthMonth.value = picked.$1;
    c.birthYear.value = picked.$2;
  }

  Future<void> _pickLanguages(BuildContext context) async {
    final picked = await LanguagesSheet.pick(
      context,
      selected: c.languages.toList(),
    );
    if (picked != null) c.setLanguages(picked);
  }

  Widget _helper(String text, {Key? key}) => Padding(
    padding: EdgeInsets.fromLTRB(DS.s(6), DS.s(7), DS.s(6), 0),
    child: Text(text, key: key, style: OnbLook.captionStyle),
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OnbLabel(SocialStringsA.gender, required: true, top: false),
        Obx(() => GenderRows(selected: c.gender.value, onPick: (g) => c.gender.value = g)),
        const OnbLabel(SocialStringsA.birth, required: true, top: false),
        Obx(() {
          final m = c.birthMonth.value;
          final y = c.birthYear.value;
          final text = m == null || y == null ? null : '${SocialFormats.monthName(m)} $y';
          final shown = text ?? SocialStringsA.birthPrompt;
          return Semantics(
            button: true,
            label: '${SocialStringsA.birth}, $shown',
            excludeSemantics: true,
            onTap: () => _pickBirth(context),
            child: ObPickCard(
              tapKey: birthKey,
              label: shown,
              onTap: () => _pickBirth(context),
              icon: Icons.calendar_month_rounded,
              asking: text == null,
              child: Text(shown, maxLines: 1, overflow: TextOverflow.ellipsis, style: text == null ? OnbLook.valueStyle.copyWith(color: OnbLook.navy)
                    : OnbLook.valueStyle),
            ),
          );
        }),
        _helper(SocialStringsA.birthHelp),
        const OnbLabel(SocialStringsA.languages, required: true),
        Obx(() {
          final none = c.languages.isEmpty;
          return ObPickCard(
            tapKey: languagesKey,
            label: none
                ? '${SocialStringsA.languages}, ${SocialStringsA.languagesPrompt}'
                : '${SocialStringsA.languages}, ${c.languages.join(', ')}',
            onTap: () => _pickLanguages(context),
            icon: Icons.record_voice_over_rounded,
            asking: none,
            child: Text(
              SocialStringsA.languagesPrompt,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: OnbLook.valueStyle.copyWith(color: OnbLook.navy),
            ),
          );
        }),
        _helper(SocialStringsA.languagesShown),
        Obx(() {
          final picked = c.languages.toList();
          if (picked.isEmpty) return _helper(SocialStringsA.languagesNeeded);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
          padding: EdgeInsets.fromLTRB(DS.s(6), DS.s(10), DS.s(6), 0),
          child: LanguageChips(languages: picked),
              ),
              _helper(SocialStringsA.languagesCount(
                  picked.length,
                  SocialLanguages.max,
                ),
                key: languagesCounterKey,
              ),
            ],
          );
        }),
      ],
    );
  }
}

class OnboardingStepAbout extends StatelessWidget {
  const OnboardingStepAbout({super.key, required this.c, required this.aboutCtrl, required this.aboutFocus});

  static const Key counterKey = ValueKey('ob_about_counter');
  static const Key homeSkipKey = ValueKey('ob_home_skip');
  static const Key homeKey = ValueKey('ob_home_city');

  final OnboardingController c;
  final TextEditingController aboutCtrl;
  final FocusNode aboutFocus;

  Future<void> _pickHome(BuildContext context) async {
    final h = await HomeCitySheet.pick(context);
    if (h != null) c.pickHomeCity(h);
  }

  Widget _cityCard(BuildContext context, String? city, String state) =>
      ObPickCard(
        tapKey: homeKey,
        onTap: () => _pickHome(context),
        label: city == null ? SocialStringsA.addHomeCity : PickedHome(city: city, state: state).label,
        child: city == null
                    ? Text(SocialStringsA.addHomeCity, style: OnbLook.hintStyle)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(city, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                          if (state.isNotEmpty)
                            Text(state, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, OnbLook.copy, letterSpacing: 0)),
                        ],
              ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Obx(() {
          final city = c.homeCity.value;
          final has = city != null && city.isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OnbLabel(
                SocialStringsA.homeCity,
                top: false,
                trailing: has ? OnbTextAction(tapKey: homeSkipKey, label: SocialStringsA.skip, onTap: c.skipHomeCity) : null,
              ),
              _cityCard(context, has ? city : null, c.homeState.value ?? ''),
            ],
          );
        }),
        const OnbLabel(SocialStringsA.aboutLabel, required: true),
        OnbInputBox(
          focusNode: aboutFocus,
          minHeight: 190,
          counter: Obx(() => Text('${c.about.value.length}/${ProfileRules.aboutMax}',
              key: OnboardingStepAbout.counterKey, style: Ink3D.text(11.5, FontWeight.w400, OnbLook.faint, letterSpacing: 0))),
          child: TextField(
            key: const ValueKey('ob_about'),
            controller: aboutCtrl,
            focusNode: aboutFocus,
            maxLength: ProfileRules.aboutMax,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            minLines: 6,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            inputFormatters: noEmojiInputFormatters,
            scrollPadding: OnbInputBox.fieldScrollPadding,
            style: Ink3D.text(15, FontWeight.w400, Ink3D.body, height: 1.45, letterSpacing: 0),
            decoration: OnbInputBox.decoration(SocialStringsA.aboutHint),
            onChanged: (v) => c.about.value = v,
          ),
        ),
        Obx(() => c.about.value.trim().length < ProfileRules.aboutMin
            ? Padding(
                padding: EdgeInsets.fromLTRB(DS.s(6), DS.s(8), DS.s(6), 0),
                child: Text(SocialStringsA.aboutMin, style: Ink3D.text(12, FontWeight.w500, ObLook.bad, letterSpacing: 0)),
              )
            : const SizedBox.shrink()),
      ],
    );
  }
}
