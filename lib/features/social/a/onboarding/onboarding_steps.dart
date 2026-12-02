import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../config/profile_photo_strings.dart';
import '../../../../controllers/profile_photo_controller.dart';
import '../../../../design/design.dart';
import '../../../../design/extra/ext_auth.dart';
import '../../../../utils/input_formatters.dart';
import '../../../../widgets/profile_photo_circle.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_sheet.dart';
import '../../shared/social_formats.dart';
import '../edit/home_city_sheet.dart';
import '../edit/place_picker_sheet.dart';
import '../social_strings_a.dart';
import '../widgets/social_chips_a.dart';
import 'onboarding_controller.dart';

/// Onboarding look (mock `onboarding_flow_mock.html` after the taste pass): side 24, inputs 64, CTA 64.
abstract final class ObLook {
  static final ListingTone tone = ListingTone.indigo;
  static const double side = 24;
  static const double input = 64;
  static const double cta = 64;
  static const double fieldGap = 28;
  static const double radius = 18;

  /// Traveller bar (mock: basic details, role, You, Profile).
  static const int travellerSegments = 4;
  static const int segBasic = 0;
  static const int segRole = 1;
  static const int segYou = 2;
  static const int segProfile = 3;

  static List<BoxShadow> row() => DS.shadows(const [BoxShadow(color: Color(0x0F000000), offset: Offset(0, 2), blurRadius: 8)]);
}

/// Back and menu row (mock `.hdr`): white round buttons; a missing back keeps its room so the heading never moves.
class OnboardingTopBar extends StatelessWidget {
  const OnboardingTopBar({super.key, this.onBack, this.onMenu});

  final VoidCallback? onBack;
  final void Function(Rect anchor)? onMenu;

  static const Key backKey = ValueKey('ob_back');
  static const Key menuKey = ValueKey('ob_menu');

  Widget _round({required Key key, required IconData icon, required String label, required VoidCallback onTap}) {
    final size = PageHeader3D.buttonSize;
    return Tap3D(
      tapKey: key,
      onTap: onTap,
      label: label,
      exclude: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow)),
        child: Icon(icon, size: DS.s(icon == Icons.more_vert_rounded ? 22 : 28), color: ObLook.tone.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = PageHeader3D.buttonSize;
    final back = onBack;
    final menu = onMenu;
    return Padding(
      padding: DS.insets(l: 18, t: 8, r: 18),
      child: SizedBox(
        height: size,
        child: Row(
          children: [
            if (back != null) _round(key: backKey, icon: Icons.chevron_left_rounded, label: SocialStringsA.back, onTap: back) else SizedBox(width: size),
            const Spacer(),
            if (menu != null)
              Builder(
                builder: (ctx) => _round(
                  key: menuKey,
                  icon: Icons.more_vert_rounded,
                  label: SocialStringsA.obMenu,
                  onTap: () {
                    final box = ctx.findRenderObject() as RenderBox?;
                    if (box == null || !box.hasSize) return;
                    menu(box.localToGlobal(Offset.zero) & box.size);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Heading and grey line (mock `.q`); scrolls with the body so a focused field can sit above the keyboard.
class OnboardingQuestion extends StatelessWidget {
  const OnboardingQuestion({super.key, required this.title, required this.sub});

  final String title;
  final String sub;

  static const Key titleKey = ValueKey('ob_title');
  static const Key subKey = ValueKey('ob_sub');

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: ObLook.side, t: 34, r: ObLook.side),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(title, key: titleKey, style: Ink3D.text(26, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0))),
            Gap.v(10),
            Text(sub, key: subKey, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          ],
        ),
      );
}

/// One onboarding page: fixed top row and thin segmented bar (never move), scrolling question + body, footer pinned
/// in [KeyboardDock] (the only part that rides the keyboard). Body under [KeyboardShield]: no rebuild per keyboard frame.
class OnboardingShell extends StatelessWidget {
  const OnboardingShell({
    super.key,
    required this.title,
    required this.sub,
    required this.body,
    required this.footer,
    this.segments = 0,
    this.segment = 0,
    this.onBack,
    this.onMenu,
    this.scroll,
  });

  final String title;
  final String sub;
  final Widget body;
  final Widget footer;
  final int segments;
  final int segment;
  final VoidCallback? onBack;
  final void Function(Rect anchor)? onMenu;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: DesignColors.scaffold,
        body: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: DecoratedBox(
            decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
            child: SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: FlowLook.maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      OnboardingTopBar(onBack: onBack, onMenu: onMenu),
                      if (segments > 0) FlowStepBar(tone: ObLook.tone, count: segments, index: segment),
                      Expanded(
                        child: KeyboardShield(
                          child: SingleChildScrollView(
                            controller: scroll,
                            physics: const BouncingScrollPhysics(),
                            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.only(bottom: DS.s(24)),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                OnboardingQuestion(title: title, sub: sub),
                                Padding(padding: DS.gapInsets(l: ObLook.side, t: 30, r: ObLook.side), child: body),
                              ],
                            ),
                          ),
                        ),
                      ),
                      KeyboardDock(safeArea: false, child: footer),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Field label (mock `.lb`): 28 above (none for the first), 12 below, optional quiet trailing action.
class OnboardingFieldLabel extends StatelessWidget {
  const OnboardingFieldLabel(this.text, {super.key, this.top = true, this.trailing});

  final String text;
  final bool top;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(DS.s(2), top ? DS.gv(ObLook.fieldGap) : 0, DS.s(2), DS.gv(12)),
        child: Row(
          children: [
            Expanded(child: Text(text, style: Ink3D.text(13, FontWeight.w600, Ink3D.sub))),
            ?trailing,
          ],
        ),
      );
}

/// Quiet text action on a label row or a card (mock `.skp`).
class OnboardingSkip extends StatelessWidget {
  const OnboardingSkip({super.key, required this.onTap, this.label = SocialStringsA.skip, this.tapKey});

  final VoidCallback onTap;
  final String label;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) => Tap3D(
        tapKey: tapKey,
        onTap: onTap,
        label: label,
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(32), minWidth: DS.s(44)),
          child: Center(child: Text(label, style: Ink3D.text(12.5, FontWeight.w600, Form3D.hint, letterSpacing: 0))),
        ),
      );
}

/// White input box (mock `.inp`): radius 18, 2 px border (idle outline, tone on focus, red when [bad]).
class OnboardingBox extends StatefulWidget {
  const OnboardingBox({super.key, required this.child, this.focusNode, this.bad = false, this.locked = false, this.height = ObLook.input, this.selected = false});

  final Widget child;
  final FocusNode? focusNode;
  final bool bad;
  final bool locked;
  final bool selected;
  final double height;

  @override
  State<OnboardingBox> createState() => _OnboardingBoxState();
}

class _OnboardingBoxState extends State<OnboardingBox> {
  @override
  void initState() {
    super.initState();
    widget.focusNode?.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant OnboardingBox old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode?.removeListener(_onFocus);
      widget.focusNode?.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocus);
    super.dispose();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final focus = (widget.focusNode?.hasFocus ?? false) && !widget.locked;
    final edge = widget.bad
        ? Form3D.error
        : focus || widget.selected
            ? ObLook.tone.g2
            : widget.locked
                ? AuthInk.bone
                : Form3D.outline;
    return Container(
      constraints: BoxConstraints(minHeight: DS.s(widget.height)),
      padding: DS.sym(h: 16),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: widget.locked ? AuthInk.boneLight : DesignColors.surface,
        borderRadius: DS.circular(ObLook.radius),
        border: Border.all(color: edge, width: DS.s(2)),
        boxShadow: widget.locked ? null : FlowLook.input(),
      ),
      child: widget.child,
    );
  }
}

/// Pinned footer (mock `.foot`): red hint line above the CTA, the CTA 64, optional link under it.
class OnboardingBottom extends StatelessWidget {
  const OnboardingBottom({super.key, required this.label, required this.enabled, required this.loading, required this.onTap, this.hint, this.link, this.above});

  final String label;
  final bool enabled;
  final bool loading;
  final VoidCallback onTap;
  final String? hint;
  final Widget? link;
  final Widget? above;

  static const Key buttonKey = ValueKey('ob_next');
  static const Key hintKey = ValueKey('ob_hint');

  @override
  Widget build(BuildContext context) {
    final h = hint;
    final bottom = FlowKeyboard.footerGap(context, closed: DS.s(26), open: DS.s(10)) + FlowKeyboard.safeBelow(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(ObLook.side), DS.gv(14), DS.s(ObLook.side), bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (above != null) ...[above!, Gap.v(12)],
          if (h != null && h.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(bottom: DS.gv(10)),
              child: Text(h, key: hintKey, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, AuthInk.badText, letterSpacing: 0)),
            ),
          GradientPillButton(key: buttonKey, tone: ObLook.tone, label: label, onTap: onTap, enabled: enabled, loading: loading, height: ObLook.cta),
          ?link,
        ],
      ),
    );
  }
}

class SelectPill extends StatelessWidget {
  const SelectPill({super.key, required this.text, required this.hint, required this.onTap, this.pillKey});

  final String? text;
  final String hint;
  final VoidCallback onTap;
  final Key? pillKey;

  @override
  Widget build(BuildContext context) {
    final v = text;
    return Tap3D(
      tapKey: pillKey,
      onTap: onTap,
      label: v ?? hint,
      exclude: true,
      child: OnboardingBox(
        selected: v != null,
        child: Row(
          children: [
            Expanded(
              child: Text(v ?? hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: v == null ? AuthPillInput.hintStyle : AuthPillInput.nameStyle),
            ),
            Icon(Icons.expand_more_rounded, size: DS.s(22), color: Form3D.hint),
          ],
        ),
      ),
    );
  }
}

abstract final class ChoiceSheet {
  static Future<T?> pick<T>(BuildContext context, {required String title, required List<T> values, required String Function(T) label, T? selected}) =>
      BuddySheet.show<T>(
        context,
        title: title,
        art: ListingArt.calendar,
        builder: (c) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final v in values)
              Tap3D(
                onTap: () => Navigator.of(c).pop(v),
                label: label(v),
                selected: v == selected,
                exclude: true,
                child: Padding(
                  padding: DS.sym(h: 6, v: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(label(v),
                            style: Ink3D.text(16, v == selected ? FontWeight.w700 : FontWeight.w500, v == selected ? BuddyLook.indigoText : Ink3D.title, letterSpacing: 0)),
                      ),
                      if (v == selected) Icon(Icons.check_rounded, size: DS.s(20), color: BuddyLook.indigoText),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Gender (mock `.gcards`): three white cards 128 high, gap 14; the picked one takes the tone gradient and a check badge.
class GenderCards extends StatelessWidget {
  const GenderCards({super.key, required this.selected, required this.onPick});

  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < SocialStringsA.genders.length; i++) ...[
          if (i > 0) Gap.h(14),
          Expanded(child: _card(SocialStringsA.genders[i], ObLook.tone)),
        ],
      ],
    );
  }

  Widget _card(String g, ListingTone tone) {
    final on = g == selected;
    return Tap3D(
      tapKey: ValueKey('ob_gender_$g'),
      onTap: () => onPick(g),
      label: g,
      selected: on,
      exclude: true,
      child: Container(
        height: DS.s(128),
        padding: EdgeInsets.only(bottom: DS.s(10)),
        decoration: BoxDecoration(
          gradient: on ? tone.gradient : null,
          color: on ? null : DesignColors.surface,
          borderRadius: DS.br(CardRadius.card),
          boxShadow: on ? tone.glow(blur: 10, dy: 6) : ObLook.row(),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ExcludeSemantics(child: Art3D(asset: SocialArtA.gender(g), size: 58, shadowBlur: 4, shadowOffset: const Offset(3, 5))),
                Gap.v(6),
                Text(g, maxLines: 1, style: Ink3D.text(15, FontWeight.w700, on ? DesignColors.onPrimary : Ink3D.body, letterSpacing: 0)),
              ],
            ),
            if (on)
              Positioned(
                right: DS.s(8),
                top: DS.s(8),
                child: Container(
                  width: DS.s(26),
                  height: DS.s(26),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: DesignColors.surface, boxShadow: DS.shadows(Form3D.badge)),
                  child: Icon(Icons.check_rounded, size: DS.s(16), color: tone.g2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Photo row (mock O4): white card, dashed circle 56, "Add a photo" + why, quiet Skip. Tap = [onTap].
class OnboardingPhotoRow extends StatelessWidget {
  const OnboardingPhotoRow({super.key, required this.controller, required this.onTap, this.url, this.onSkip});

  final ProfilePhotoController controller;
  final VoidCallback onTap;
  final String? url;
  final VoidCallback? onSkip;

  static const double _photo = 56;
  static const Key skipKey = ValueKey('ob_photo_skip');

  @override
  Widget build(BuildContext context) {
    final tone = ObLook.tone;
    return Obx(() {
      final local = controller.localPath.value;
      final busy = controller.busy.value;
      final failed = controller.failed.value && local != null;
      final skip = onSkip;
      return Container(
        padding: DS.insets(l: 14, t: 12, r: 10, b: 12),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(ObLook.radius), boxShadow: ObLook.row()),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                enabled: !busy,
                label: ProfilePhotoStrings.semProfilePhoto,
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: busy ? null : onTap,
                  child: Row(
                    children: [
                      SizedBox.square(
                        dimension: DS.s(_photo),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: CustomPaint(
                                painter: DashedRRectPainter(
                                  line: Form3D.wash(tone, Alpha.half),
                                  fill: Colors.transparent,
                                  radius: DS.circular(_photo / 2),
                                  stroke: DS.s(2),
                                  dash: DS.s(5),
                                  gap: DS.s(3),
                                ),
                              ),
                            ),
                            Center(
                              child: ProfilePhotoCircle(
                                size: DS.s(_photo - 6),
                                url: url,
                                localPath: local,
                                placeholderPath: controller.placeholderPath,
                                busy: busy,
                                progress: busy ? controller.progress.value : null,
                                ring: false,
                                fallback: ColoredBox(
                                  color: DesignColors.surface,
                                  child: Center(child: Icon(Icons.photo_camera_rounded, size: DS.s(22), color: tone.g2)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Gap.h(14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(SocialStringsA.addPhoto, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                            Gap.v(2),
                            failed
                                ? Text(ProfilePhotoStrings.uploadFailed, style: Ink3D.text(12.5, FontWeight.w600, AuthInk.badText, height: 1.4))
                                : Text(SocialStringsA.addPhotoWhy, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (skip != null && !busy) OnboardingSkip(tapKey: skipKey, onTap: skip),
          ],
        ),
      );
    });
  }
}

/// Traveller wizard step 1 (mock O8): gender cards, then Month and Year pills that open their own sheets.
class OnboardingStepYou extends StatelessWidget {
  const OnboardingStepYou({super.key, required this.c});

  final OnboardingController c;

  Future<void> _pickMonth(BuildContext context) async {
    final m = await ChoiceSheet.pick<int>(context,
        title: SocialStringsA.month, values: List.generate(12, (i) => i + 1), label: SocialFormats.monthName, selected: c.birthMonth.value);
    if (m != null) c.birthMonth.value = m;
  }

  Future<void> _pickYear(BuildContext context) async {
    final y = await ChoiceSheet.pick<int>(context, title: SocialStringsA.year, values: c.years, label: (v) => '$v', selected: c.birthYear.value);
    if (y != null) c.birthYear.value = y;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OnboardingFieldLabel(SocialStringsA.gender, top: false),
        Obx(() => GenderCards(selected: c.gender.value, onPick: (g) => c.gender.value = g)),
        const OnboardingFieldLabel(SocialStringsA.birth),
        Obx(() => Row(
              children: [
                Expanded(
                  child: SelectPill(
                    pillKey: const ValueKey('ob_month'),
                    text: c.birthMonth.value == null ? null : SocialFormats.monthName(c.birthMonth.value!),
                    hint: SocialStringsA.month,
                    onTap: () => _pickMonth(context),
                  ),
                ),
                Gap.h(12),
                Expanded(
                  child: SelectPill(
                    pillKey: const ValueKey('ob_year'),
                    text: c.birthYear.value?.toString(),
                    hint: SocialStringsA.year,
                    onTap: () => _pickYear(context),
                  ),
                ),
              ],
            )),
        Padding(
          padding: EdgeInsets.fromLTRB(DS.s(2), DS.gv(18), 0, 0),
          child: Text(SocialStringsA.birthHelp, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
        ),
      ],
    );
  }
}

/// Traveller wizard step 2 (mock O10): home city pill (optional, Skip) and the About box with its counter inside.
class OnboardingStepAbout extends StatelessWidget {
  const OnboardingStepAbout({super.key, required this.c, required this.aboutCtrl, required this.aboutFocus});

  static const Key counterKey = ValueKey('ob_about_counter');
  static const Key homeSkipKey = ValueKey('ob_home_skip');

  final OnboardingController c;
  final TextEditingController aboutCtrl;
  final FocusNode aboutFocus;

  Future<void> _pickHome(BuildContext context) async {
    final h = await HomeCitySheet.pick(context);
    if (h != null) c.pickHomeCity(h);
  }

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
              OnboardingFieldLabel(
                SocialStringsA.homeCity,
                top: false,
                trailing: has ? OnboardingSkip(tapKey: homeSkipKey, onTap: c.skipHomeCity) : null,
              ),
              SelectPill(
                pillKey: const ValueKey('ob_home_city'),
                text: has ? PickedHome(city: city, state: c.homeState.value ?? '').label : null,
                hint: SocialStringsA.addHomeCity,
                onTap: () => _pickHome(context),
              ),
            ],
          );
        }),
        Padding(
          padding: EdgeInsets.fromLTRB(DS.s(2), DS.gv(32), DS.s(2), DS.gv(12)),
          child: Text(SocialStringsA.aboutYou, style: Ink3D.text(13, FontWeight.w600, Ink3D.sub)),
        ),
        Stack(
          children: [
            OnboardingBox(
              focusNode: aboutFocus,
              height: 176,
              child: Padding(
                padding: EdgeInsets.only(top: DS.s(10), bottom: DS.s(34)),
                child: TextField(
                  key: const ValueKey('ob_about'),
                  controller: aboutCtrl,
                  focusNode: aboutFocus,
                  maxLength: ProfileRules.aboutMax,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                  minLines: 4,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: noEmojiInputFormatters,
                  scrollPadding: EdgeInsets.all(DS.s(FlowLook.scrollPad + 40)),
                  style: Ink3D.text(16, FontWeight.w400, Ink3D.body, height: 1.45, letterSpacing: 0),
                  decoration: AuthPillInput.decoration(SocialStringsA.aboutHint).copyWith(hintStyle: Ink3D.text(16, FontWeight.w400, Form3D.hint, letterSpacing: 0)),
                  onChanged: (v) => c.about.value = v,
                ),
              ),
            ),
            Positioned(
              right: DS.s(18),
              bottom: DS.s(14),
              child: Obx(() => Text('${c.about.value.length}/${ProfileRules.aboutMax}',
                  key: OnboardingStepAbout.counterKey, style: Ink3D.text(13, FontWeight.w500, Ink3D.grey, letterSpacing: 0))),
            ),
          ],
        ),
        Obx(() => c.about.value.trim().isEmpty
            ? Padding(
                padding: EdgeInsets.fromLTRB(DS.s(2), DS.gv(8), DS.s(2), 0),
                child: Text(SocialStringsA.needed, style: Ink3D.text(12, FontWeight.w500, AuthInk.badText, letterSpacing: 0)),
              )
            : const SizedBox.shrink()),
      ],
    );
  }
}
