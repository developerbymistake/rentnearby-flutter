import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/profile_photo_strings.dart';
import '../../../../controllers/auth_controller.dart';
import '../../../../controllers/profile_photo_controller.dart';
import '../../../../design/design.dart';
import '../../../../utils/app_toast.dart';
import '../../../../widgets/profile_photo_circle.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../shared/social_formats.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';
import '../profile/profile_completion.dart';
import '../profile/profile_look.dart';
import '../profile/profile_sections.dart';
import '../profile/profile_strings.dart';
import '../profile/seeker_profile_screen.dart';
import '../social_strings_a.dart';
import 'edit_profile_controller.dart';
import 'edit_profile_sheets.dart';
import 'home_city_sheet.dart';
import 'place_picker_sheet.dart';

/// P3: our real fields as row cards. A missing field shows a green Add and its +% pill, the ring grows as fields fill;
/// Save (top right) stays grey until something changes and the existing Save rule passes.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  static const Key saveKey = ValueKey('edit_save');
  static const Key removePhotoKey = ValueKey('edit_remove_photo');
  static const Key changePhotoKey = ValueKey('edit_change_photo');
  static const Key nameKey = ValueKey('edit_row_name');
  static const Key genderKey = ValueKey('edit_row_gender');
  static const Key homeKey = ValueKey('edit_row_home');
  static const Key aboutKey = ValueKey('edit_row_about');
  static const Key interestsKey = ValueKey('edit_row_interests');
  static const Key skillsKey = ValueKey('edit_row_skills');
  static const Key placesKey = ValueKey('edit_row_places');
  static const Key ringKey = ValueKey('edit_ring');

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final String _tag = 'edit-profile-${identityHashCode(this)}';
  late final EditProfileController c = Get.put(EditProfileController(), tag: _tag);

  @override
  void dispose() {
    Get.delete<EditProfileController>(tag: _tag);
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

  Widget _saveButton() => Obx(() => Padding(
        padding: DS.gapInsets(l: 8),
        child: WhitePillButton(
          key: EditProfileScreen.saveKey,
          tone: ProfileLook.tone,
          label: ProfileStrings.save,
          onGradient: true,
          enabled: c.canSave,
          height: ProfileLook.headerPill,
          fontSize: ProfileLook.headerPillFont,
          expand: false,
          onTap: _save,
        ),
      ));

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final p = c.original.value;
      return BuddyPage(
        title: ProfileStrings.editProfile,
        trailing: [if (p != null) _saveButton()],
        body: p == null
            ? (c.loadFailed.value || !c.loading.value
                ? Padding(
                    padding: DS.gapInsets(t: 40),
                    child: StateCard.error(title: SocialStringsA.profileLoadFailed, actionLabel: SocialStrings.retry, onAction: c.reload),
                  )
                : Padding(padding: DS.gapInsets(l: 20, t: 12, r: 20), child: SkeletonBox(height: DS.s(160), borderRadius: DS.circular(28))))
            : _form(p),
      );
    });
  }

  Widget _photo() {
    final photo = ProfilePhotoController.ensure();
    final auth = Get.find<AuthController>();
    final inner = DS.s(ProfileLook.ringEdit - 2 * (CompletionRing.stroke + CompletionRing.border));
    return Obx(() {
      final busy = photo.busy.value;
      final failed = photo.failed.value && photo.localPath.value != null;
      final hasPhoto = auth.user.value?.profilePhotoUrl != null;
      final percent = ProfileCompletion.percent(ProfileCompletion.filled(
        hasPhoto: hasPhoto,
        about: c.about.value,
        interests: c.interests.length,
        skills: c.skills.length,
        places: c.places.length,
        homeCity: c.homeCity.value,
      ));
      final p = c.original.value;
      return Column(
        children: [
          Gap.v(12),
          Tap3D(
            onTap: busy ? null : () => failed ? photo.retryChange() : photo.change(context),
            label: ProfileStrings.changePhoto,
            exclude: true,
            child: CompletionRing(
              key: EditProfileScreen.ringKey,
              percent: percent,
              size: ProfileLook.ringEdit,
              child: ProfilePhotoCircle(
                size: inner,
                url: auth.user.value?.profilePhotoUrl,
                localPath: busy ? photo.localPath.value : null,
                placeholderPath: photo.placeholderPath,
                busy: busy,
                failed: failed,
                ring: false,
                failColor: ListingTone.coral.g1,
                fallback: DecoratedBox(
                  decoration: BoxDecoration(gradient: ProfileLook.tone.gradient),
                  child: Center(child: Text(p?.initial ?? '', style: Ink3D.text(36, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0))),
                ),
              ),
            ),
          ),
          Gap.v(6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: DS.gh(18),
            children: [
              _link(ProfileStrings.changePhoto, busy ? null : () => photo.change(context), ProfileLook.tagInk, key: EditProfileScreen.changePhotoKey),
              if (hasPhoto)
                _link(ProfilePhotoStrings.remove, busy ? null : photo.remove, BuddyLook.note[NoteToneColor.danger]!.$2, key: EditProfileScreen.removePhotoKey),
            ],
          ),
          Gap.v(8),
        ],
      );
    });
  }

  Widget _link(String label, VoidCallback? onTap, Color ink, {Key? key}) => Tap3D(
        tapKey: key,
        onTap: onTap,
        label: label,
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch)),
          child: Center(widthFactor: 1, child: Text(label, style: Ink3D.text(14, FontWeight.w700, ink, letterSpacing: 0))),
        ),
      );

  Widget _form(MyProfile p) {
    final age = SeekerProfileScreen.ageOf(p.birthMonth, p.birthYear);
    return Obx(() {
      final home = c.homeCity.value;
      final about = c.about.value.trim();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _photo(),
          EditRow(
            key: EditProfileScreen.nameKey,
            icon: Icons.person_rounded,
            label: ProfileStrings.name,
            value: c.name.value.trim().isEmpty ? null : c.name.value.trim(),
            placeholder: SocialStringsA.fullNameHint,
            locked: c.nameLocked,
            onTap: _openName,
          ),
          EditRow(
            key: EditProfileScreen.genderKey,
            icon: Icons.cake_rounded,
            label: ProfileStrings.genderBirth,
            value: age == null ? p.gender : '${p.gender}, $age',
            locked: true,
            onTap: () => AppToast.info(ProfileStrings.lockedNote),
          ),
          EditRow(
            key: EditProfileScreen.homeKey,
            icon: Icons.home_rounded,
            label: ProfileStrings.homeCity,
            value: home == null || home.isEmpty ? null : PickedHome(city: home, state: c.homeState.value ?? '').label,
            placeholder: ProfileStrings.addHomeCity,
            note: ProfileStrings.homeCityNote,
            gain: ProfileCompletion.weight[ProfileField.homeCity]!,
            onTap: _pickHome,
          ),
          EditRow(
            key: EditProfileScreen.aboutKey,
            icon: Icons.edit_note_rounded,
            label: ProfileStrings.aboutYou,
            value: about.isEmpty ? null : about,
            placeholder: ProfileStrings.aboutHint,
            gain: ProfileCompletion.weight[ProfileField.about]!,
            onTap: () => EditProfileSheets.about(context, c),
          ),
          EditRow(
            key: EditProfileScreen.interestsKey,
            icon: Icons.favorite_rounded,
            label: ProfileStrings.interestsRow,
            value: c.interests.isEmpty ? null : c.interests.join(', '),
            placeholder: ProfileStrings.addInterests,
            gain: ProfileCompletion.weight[ProfileField.interests]!,
            onTap: () => EditProfileSheets.picks(context, c, skills: false),
          ),
          EditRow(
            key: EditProfileScreen.skillsKey,
            icon: Icons.build_rounded,
            label: ProfileStrings.skillsRow,
            value: c.skills.isEmpty ? null : c.skills.join(', '),
            placeholder: ProfileStrings.addSkills,
            gain: ProfileCompletion.weight[ProfileField.skills]!,
            onTap: () => EditProfileSheets.picks(context, c, skills: true),
          ),
          EditRow(
            key: EditProfileScreen.placesKey,
            icon: Icons.place_rounded,
            label: ProfileStrings.placesRow,
            value: c.places.isEmpty ? null : c.places.join(', '),
            placeholder: ProfileStrings.addPlaces,
            gain: ProfileCompletion.weight[ProfileField.places]!,
            onTap: () => EditProfileSheets.places(context, c, pick: PlacePickerSheet.pick),
          ),
          Padding(
            padding: DS.gapInsets(l: 30, t: 6, r: 30, b: 16),
            child: Text(ProfileStrings.suggested, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          ),
        ],
      );
    });
  }
}

/// One P3 row card (mock `.edr`): icon tile, small label, value (or the grey prompt), and on the right the chevron,
/// a lock, or for a missing field the green Add and the +% pill.
class EditRow extends StatelessWidget {
  const EditRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.placeholder,
    this.note,
    this.gain,
    this.locked = false,
  });

  final IconData icon;
  final String label;
  final String? value;
  final String? placeholder;
  final String? note;
  final int? gain;
  final bool locked;
  final VoidCallback onTap;

  static const Key addKey = ValueKey('edit_row_add');
  static const Key gainKey = ValueKey('edit_row_gain');

  @override
  Widget build(BuildContext context) {
    final missing = value == null;
    final g = gain;
    final Widget trailing;
    if (locked) {
      trailing = Icon(Icons.lock_rounded, size: DS.s(16), color: Form3D.hint);
    } else if (missing && g != null) {
      trailing = Wrap(
        spacing: DS.gh(6),
        runSpacing: DS.gv(4),
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            key: addKey,
            padding: DS.sym(h: 10, v: 3),
            decoration: BoxDecoration(color: ProfileLook.addFill, borderRadius: DS.circular(12)),
            child: Text(ProfileStrings.add, maxLines: 1, style: Ink3D.text(12, FontWeight.w700, ProfileLook.addInk, letterSpacing: 0)),
          ),
          Container(
            key: gainKey,
            padding: DS.sym(h: 8, v: 2),
            decoration: BoxDecoration(color: ProfileLook.pctFill, borderRadius: DS.circular(11)),
            child: Text(ProfileStrings.plusPct(g), maxLines: 1, style: Ink3D.text(11, FontWeight.w700, ProfileLook.pctInk, letterSpacing: 0)),
          ),
        ],
      );
    } else {
      trailing = Icon(Icons.chevron_right_rounded, size: DS.s(22), color: DesignColors.textDisabled);
    }
    return Padding(
      padding: DS.gapInsets(l: 20, r: 20, b: 10),
      child: Tap3D(
        onTap: onTap,
        label: '$label, ${value ?? placeholder ?? ''}',
        exclude: true,
        child: Container(
          padding: DS.sym(h: 14, v: 13),
          decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(18), boxShadow: ProfileLook.cardShadow),
          child: Row(
            children: [
              Container(
                width: DS.s(40),
                height: DS.s(40),
                decoration: BoxDecoration(color: ProfileLook.rowIconFill, borderRadius: DS.circular(12)),
                child: Icon(icon, size: DS.s(20), color: ProfileLook.tagInk),
              ),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                    Text(value ?? placeholder ?? '',
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                    if (note != null) Text(note!, style: Ink3D.text(11.5, FontWeight.w400, Ink3D.grey, height: 1.35, letterSpacing: 0)),
                  ],
                ),
              ),
              Gap.h(8),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}
