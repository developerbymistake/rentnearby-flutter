import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../config/app_routes.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../../controllers/user_photos_controller.dart';
import '../../../../design/design.dart';
import '../../../../utils/app_toast.dart';
import '../../../../widgets/profile_photo_circle.dart';
import '../../../buddy/shared/widgets/buddy_bottom_bar.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../shared/social_formats.dart';
import '../../shared/social_me_controller.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';
import '../onboarding/onboarding_languages.dart';
import '../photos/photos_strings.dart';
import '../profile/profile_completion.dart';
import '../profile/profile_look.dart';
import '../profile/profile_sections.dart';
import '../profile/profile_strings.dart';
import '../social_strings_a.dart';
import 'edit_profile_controller.dart';
import 'edit_profile_sheets.dart';
import 'home_city_sheet.dart';

/// P3: deep blue top with the photo and completion bar, one card for the basics, one card per other field. A missing
/// field shows a dashed add row with its +% pill; Save is pinned below and stays off until the existing rule passes.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  static const Key saveKey = ValueKey('edit_save');
  static const Key changePhotoKey = ValueKey('edit_change_photo');
  static const Key photosKey = ValueKey('edit_row_photos');
  static const Key nameKey = ValueKey('edit_row_name');
  static const Key genderKey = ValueKey('edit_row_gender');
  static const Key homeKey = ValueKey('edit_row_home');
  static const Key aboutKey = ValueKey('edit_row_about');
  static const Key interestsKey = ValueKey('edit_row_interests');
  static const Key skillsKey = ValueKey('edit_row_skills');
  static const Key languagesKey = ValueKey('edit_row_languages');
  static const Key ringKey = ValueKey('edit_ring');
  static const Key coverKey = ValueKey('edit_cover');

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final String _tag = 'edit-profile-${identityHashCode(this)}';
  late final EditProfileController c = Get.put(EditProfileController(), tag: _tag);
  late final UserPhotosController _photos = Get.put(
    UserPhotosController(),
    tag: _tag,
  );

  final ValueNotifier<bool> _scrolled = ValueNotifier(false);

  static const Color _progress = Color(0xFF34D399);

  @override
  void initState() {
    super.initState();
    _photos.load();
  }

  @override
  void dispose() {
    _scrolled.dispose();
    Get.delete<EditProfileController>(tag: _tag);
    Get.delete<UserPhotosController>(tag: _tag);
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final error = await c.save();
    if (!mounted) return;
    if (error == null) {
      AppToast.success(ProfileStrings.saved);
    } else {
      AppToast.error(error);
    }
  }

  bool _photosOpen = false;

  Future<void> _openPhotos() async {
    if (_photosOpen) return;
    _photosOpen = true;
    try {
      await Get.toNamed(AppRoutes.yourPhotos);
    } finally {
      _photosOpen = false;
    }
    if (mounted) _photos.load();
  }

  Future<void> _pickLanguages() async {
    final picked = await LanguagesSheet.pick(
      context,
      selected: c.languages.toList(),
    );
    if (picked != null) c.setLanguages(picked);
  }

  Future<void> _pickHome() async {
    final h = await HomeCitySheet.pick(context);
    if (h == null) return;
    c.homeCity.value = h.city;
    c.homeState.value = h.state.isEmpty ? null : h.state;
  }

  void _openName() {
    final until = c.nameLockedUntil.value;
    if (until != null) {
      AppToast.info(SocialStringsA.nameAgainOn(SocialFormats.dayMonth(until)));
      return;
    }
    EditProfileSheets.name(context, c);
  }

  Widget _saveBar() => BuddyBottomBar(
        children: [
          Obx(() => GradientPillButton(
                key: EditProfileScreen.saveKey,
                tone: ProfileLook.tone,
                label: ProfileStrings.save,
                enabled: c.canSave,
                height: 52,
                onTap: _save,
              )),
        ],
      );

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) _scrolled.value = n.metrics.pixels > 0;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Obx(() {
      final p = c.original.value;
      if (p == null) {
        return BuddyPage(
          title: ProfileStrings.editProfile,
          body: c.loadFailed.value || !c.loading.value
              ? Padding(
                  padding: DS.gapInsets(t: 40),
                  child: StateCard.error(title: SocialStringsA.profileLoadFailed, actionLabel: SocialStrings.retry, onAction: c.reload),
                )
              : Padding(padding: DS.gapInsets(l: 20, t: 12, r: 20), child: SkeletonBox(height: DS.s(160), borderRadius: DS.circular(28))),
        );
      }
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: ModuleHeader.lightIcons,
        child: NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: BuddyPage(
            title: ProfileStrings.editProfile,
            header: const SizedBox.shrink(),
            body: _form(p, top),
            bottomBar: _saveBar(),
            // The blue top scrolls away; the status bar keeps its dark band so its white icons stay readable.
            overlay: Positioned(
              left: 0,
              top: 0,
              right: 0,
              height: top,
              child: ValueListenableBuilder<bool>(
                valueListenable: _scrolled,
                builder: (_, on, _) => on ? const ColoredBox(color: DesignColors.brandNavy) : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
    });
  }

  Widget _cover(MyProfile p, double top) {
    final auth = Get.find<AuthController>();
    final size = DS.s(118);
    final ring = DS.s(4);
    return ClipRRect(
      key: EditProfileScreen.coverKey,
      borderRadius: DS.br(const BorderRadius.vertical(bottom: Radius.circular(32))),
      child: OnbBlue(
        child: Padding(
          padding: EdgeInsets.fromLTRB(DS.s(16), top + OnbLook.headerGap, DS.s(16), DS.s(20)),
          child: Obx(() {
            final hasPhoto = ProfileCompletion.hasPhotos(
              _photos.loaded.value
                  ? _photos.count
                  : SocialMeController.maybe?.me.value?.photoCount,
            );
            final percent = ProfileCompletion.percent(ProfileCompletion.filled(
              hasPhoto: hasPhoto,
              about: c.about.value,
              interests: c.interests.length,
              skills: c.skills.length,
              homeCity: c.homeCity.value,
            ));
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  alignment: Alignment.topCenter,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: DS.gv(18)),
                      child: Tap3D(
                        onTap: _openPhotos,
                        label: ProfileStrings.changePhoto,
                        exclude: true,
                        child: SizedBox.square(
                          dimension: size,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: EdgeInsets.all(ring),
                                decoration: const BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle),
                                child: ProfilePhotoCircle(
                                  size: size - 2 * ring,
                                  url: auth.user.value?.profilePhotoUrl,
                                  ring: false,
                                  fallback: ColoredBox(
                                    color: BrightCard.pairs[2].end,
                                    child: Center(child: Text(p.initial, style: Ink3D.text(36, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0))),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: DS.s(2),
                                child: Container(
                                  width: DS.s(38),
                                  height: DS.s(38),
                                  decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.whiteBtn)),
                                  child: const Center(child: Art3D(asset: ListingArt.camera, size: 24, shadowBlur: 2, shadowOffset: Offset(1, 2))),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      child: OnbHeaderButton(
                        icon: Icons.chevron_left_rounded,
                        label: MaterialLocalizations.of(context).backButtonTooltip,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                  ],
                ),
                Gap.v(4),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: DS.gh(18),
                  children: [
                    _link(ProfileStrings.changePhoto,
                      _openPhotos,
                      key: EditProfileScreen.changePhotoKey,
                    ),
                  ],
                ),
                Gap.v(6),
                Column(
                  key: EditProfileScreen.ringKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(ProfileStrings.completeLabel(percent), style: Ink3D.text(12, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
                    Gap.v(6),
                    ClipRRect(
                      borderRadius: DS.circular(4),
                      child: LinearProgressIndicator(
                        value: percent / 100,
                        minHeight: DS.s(8),
                        color: _progress,
                        backgroundColor: DesignColors.onPrimary.withValues(alpha: Alpha.v22),
                      ),
                    ),
                  ],
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _link(String label, VoidCallback? onTap, {Key? key}) => Tap3D(
        tapKey: key,
        onTap: onTap,
        label: label,
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch)),
          child: Center(widthFactor: 1, child: Text(label, style: Ink3D.text(14, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0))),
        ),
      );

  Widget _card(Widget child) => Container(
        margin: DS.gapInsets(l: 16, t: 12, r: 16),
        padding: DS.sym(h: 16, v: 6),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(ProfileLook.cardRadius), boxShadow: ProfileLook.cardShadow),
        child: child,
      );

  Widget _form(MyProfile p, double top) {
    return Obx(() {
      final home = c.homeCity.value;
      final about = c.about.value.trim();
      final line = Divider(height: 1, thickness: 1, color: Form3D.outline);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _cover(p, top),
          _card(Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              EditRow(
                key: EditProfileScreen.nameKey,
                label: ProfileStrings.name,
                required: true,
                value: c.name.value.trim().isEmpty ? null : c.name.value.trim(),
                placeholder: SocialStringsA.fullNameHint,
                locked: c.nameLocked,
                onTap: _openName,
              ),
              line,
              EditRow(
                key: EditProfileScreen.genderKey,
                label: ProfileStrings.genderBirth,
                value: p.gender,
                  locked: true,
                onTap: () => AppToast.info(ProfileStrings.lockedNote),
              ),
              line,
              EditRow(
                key: EditProfileScreen.homeKey,
                label: ProfileStrings.homeCity,
                value: home == null || home.isEmpty ? null : PickedHome(city: home, state: c.homeState.value ?? '').label,
                placeholder: ProfileStrings.addHomeCity,
                note: ProfileStrings.homeCityNote,
                gain: ProfileCompletion.weight[ProfileField.homeCity]!,
                onTap: _pickHome,
              ),
            ],
          )),
          _card(
            Obx(
              () => EditRow(
                key: EditProfileScreen.photosKey,
                label: PhotosStrings.photosRow,
                required: true,
                value: _photos.loaded.value
                    ? PhotosStrings.rowValue(_photos.count)
                    : null,
                note: PhotosStrings.shownNote,
                onTap: _openPhotos,
              ),
            ),
          ),
          _card(
            EditSection(
            key: EditProfileScreen.aboutKey,
            title: ProfileStrings.aboutYou,
            required: true,
            value: about.isEmpty ? null : about,
            placeholder: ProfileStrings.aboutHint,
            gain: ProfileCompletion.weight[ProfileField.about]!,
            onTap: () => EditProfileSheets.about(context, c),
            ),
          ),
          _card(
            EditSection(
              key: EditProfileScreen.languagesKey,
              title: SocialStringsA.languages,
              required: true,
              chips: c.languages.toList(),
              placeholder: SocialStringsA.languagesPrompt,
              note: c.languages.isEmpty
                  ? SocialStringsA.languagesNeeded
                  : SocialStringsA.languagesShown,
              onTap: _pickLanguages,
            )),
          _card(EditSection(
            key: EditProfileScreen.interestsKey,
            title: ProfileStrings.interestsRow,
            chips: c.interests.toList(),
            placeholder: ProfileStrings.addInterests,
            gain: ProfileCompletion.weight[ProfileField.interests]!,
            onTap: () => EditProfileSheets.picks(context, c, skills: false),
          )),
          _card(EditSection(
            key: EditProfileScreen.skillsKey,
            title: ProfileStrings.skillsRow,
            chips: c.skills.toList(),
            placeholder: ProfileStrings.addSkills,
            gain: ProfileCompletion.weight[ProfileField.skills]!,
            onTap: () => EditProfileSheets.picks(context, c, skills: true),
          )),
          Padding(
            padding: DS.gapInsets(l: 30, t: 14, r: 30),
            child: Text(ProfileStrings.suggested, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          ),
        ],
      );
    });
  }
}

Widget _gainPill(int gain) => Container(
      key: EditRow.gainKey,
      padding: DS.sym(h: 9, v: 2),
      decoration: BoxDecoration(color: ProfileLook.addFill, borderRadius: DS.circular(12)),
      child: Text(ProfileStrings.plusPct(gain), maxLines: 1, style: Ink3D.text(11, FontWeight.w700, ProfileLook.addInk, letterSpacing: 0)),
    );

Widget _mark({bool locked = false}) => Container(
      width: DS.s(32),
      height: DS.s(32),
      decoration: BoxDecoration(color: locked ? Form3D.fill : ProfileLook.rowIconFill, shape: BoxShape.circle),
      child: Icon(locked ? Icons.lock_rounded : Icons.edit_rounded, size: DS.s(16), color: locked ? Form3D.hint : ProfileLook.tagInk),
    );

/// One line of the first card: small label, value (or the grey prompt), then the pencil or lock; a missing field that
/// counts also shows its +% pill.
class EditRow extends StatelessWidget {
  const EditRow({
    super.key,
    required this.label,
    required this.onTap,
    this.value,
    this.placeholder,
    this.note,
    this.gain,
    this.locked = false,
    this.required = false,
  });

  final String label;
  final String? value;
  final String? placeholder;
  final String? note;
  final int? gain;
  final bool locked;
  final bool required;
  final VoidCallback onTap;

  static const Key addKey = ValueKey('edit_row_add');
  static const Key gainKey = ValueKey('edit_row_gain');

  @override
  Widget build(BuildContext context) {
    final g = gain;
    return Tap3D(
      onTap: onTap,
      label: '$label, ${value ?? placeholder ?? ''}',
      exclude: true,
      child: Padding(
        padding: DS.sym(v: 9),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(OnbLook.labelSpan(label, Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0), required: required), maxLines: 2, overflow: TextOverflow.ellipsis),
                  Text(value ?? placeholder ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                  if (note != null) Text(note!, style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, height: 1.35, letterSpacing: 0)),
                ],
              ),
            ),
            if (!locked && value == null && g != null) ...[Gap.h(8), _gainPill(g)],
            Gap.h(8),
            _mark(locked: locked),
          ],
        ),
      ),
    );
  }
}

/// A card body of its own: title, then the text or chips with a pencil, or the dashed add row with the +% pill.
class EditSection extends StatelessWidget {
  const EditSection({
    super.key,
    required this.title,
    required this.placeholder,
    required this.onTap,
    this.gain,
    this.note,
    this.value,
    this.chips = const [],
    this.required = false,
  });

  final String title;
  final String placeholder;

  /// Null = the field adds nothing to the completion bar, so no +% pill.
  final int? gain;
  final String? note;
  final String? value;
  final List<String> chips;
  final bool required;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = value;
    final missing = text == null && chips.isEmpty;
    return Tap3D(
      onTap: onTap,
      label: '$title, ${text ?? (chips.isEmpty ? placeholder : chips.join(', '))}',
      exclude: true,
      child: Padding(
        padding: DS.sym(v: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text.rich(OnbLook.labelSpan(title, Ink3D.text(14, FontWeight.w700, Ink3D.title, letterSpacing: 0), required: required))),
                if (!missing) ...[Gap.h(8), _mark()],
              ],
            ),
            Gap.v(9),
            if (missing)
              CustomPaint(
                key: EditRow.addKey,
                painter: DashedRRectPainter(
                  line: Form3D.wash(ProfileLook.tone, 0.45),
                  fill: DesignColors.surface,
                  radius: DS.circular(18),
                  stroke: DS.s(2),
                  dash: DS.s(7),
                  gap: DS.s(5),
                ),
                child: Padding(
                  padding: DS.sym(h: 14, v: 12),
                  child: Row(
                    children: [
                      Expanded(child: Text('+ $placeholder', style: Ink3D.text(13, FontWeight.w700, ProfileLook.tagInk, letterSpacing: 0))),
                      if (gain != null) ...[Gap.h(8),
                      _gainPill(gain!)],
                    ],
                  ),
                ),
              )
            else if (text != null)
              Text(text, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0))
            else
              ProfileChipsSection.chips(chips),
            if (note != null)
              Padding(
                padding: EdgeInsets.only(top: DS.s(6)),
                child: Text(
                  note!,
                  style: Ink3D.text(
                    11.5,
                    FontWeight.w400,
                    Ink3D.grey,
                    height: 1.35,
                    letterSpacing: 0,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
