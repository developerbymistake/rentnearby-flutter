import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../onboarding/onboarding_controller.dart';
import '../profile/profile_look.dart';
import '../profile/profile_strings.dart';
import '../social_strings_a.dart';
import '../widgets/social_chips_a.dart';
import 'edit_profile_controller.dart';

/// The P3 row sheets. Each edits the controller's live values; Done closes, Save on the page sends. Text sheets keep one
/// height with the keyboard (Sheet3D sized once from the closed-keyboard room, keyboard rule 3).
abstract final class EditProfileSheets {
  static const Key nameFieldKey = ValueKey('edit_name_field');
  static const Key aboutFieldKey = ValueKey('edit_about_field');
  static const Key doneKey = ValueKey('edit_sheet_done');
  static const Key nameSheetKey = ValueKey('edit_name_sheet');
  static const Key aboutSheetKey = ValueKey('edit_about_sheet');

  static Future<void> name(BuildContext context, EditProfileController c) =>
      Sheet3D.show<void>(context, builder: (_) => _TextSheet(c: c, about: false));

  static Future<void> about(BuildContext context, EditProfileController c) =>
      Sheet3D.show<void>(context, builder: (_) => _TextSheet(c: c, about: true));

  static Future<void> picks(BuildContext context, EditProfileController c, {required bool skills}) =>
      Sheet3D.show<void>(context, builder: (_) => _PicksSheet(c: c, skills: skills));

  static Future<void> places(BuildContext context, EditProfileController c, {required Future<String?> Function(BuildContext) pick}) =>
      Sheet3D.show<void>(context, builder: (_) => _PlacesSheet(c: c, pick: pick));

  static Widget done(BuildContext context) =>
      GradientPillButton(key: doneKey, tone: ProfileLook.tone, label: ProfileStrings.done, onTap: () => Navigator.of(context).maybePop());
}

class _TextSheet extends StatefulWidget {
  const _TextSheet({required this.c, required this.about});

  final EditProfileController c;
  final bool about;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final TextEditingController _ctrl = TextEditingController(text: widget.about ? widget.c.about.value : widget.c.name.value);

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_changed);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _changed() {
    if (widget.about) {
      widget.c.about.value = _ctrl.text;
    } else {
      widget.c.name.value = _ctrl.text;
    }
  }

  void _addLine(String line) {
    widget.c.addAboutLine(line);
    _ctrl.value = TextEditingValue(text: widget.c.about.value, selection: TextSelection.collapsed(offset: widget.c.about.value.length));
  }

  @override
  Widget build(BuildContext context) {
    final about = widget.about;
    final max = about ? ProfileRules.aboutMax : ProfileRules.nameMax;
    return Sheet3D(
      key: about ? EditProfileSheets.aboutSheetKey : EditProfileSheets.nameSheetKey,
      tone: ProfileLook.tone,
      title: about ? ProfileStrings.aboutYou : ProfileStrings.name,
      size: about ? SheetSize.confirm : SheetSize.short,
      footer: EditProfileSheets.done(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          BigInputField(
            controller: _ctrl,
            fieldKey: about ? EditProfileSheets.aboutFieldKey : EditProfileSheets.nameFieldKey,
            tone: ProfileLook.tone,
            hint: about ? ProfileStrings.aboutHint : SocialStringsA.fullNameHint,
            maxLength: max,
            multiline: about,
            autofocus: true,
            action: TextInputAction.done,
            onSubmitted: (_) => Navigator.of(context).maybePop(),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _ctrl,
            builder: (_, v, _) {
              return Padding(
                padding: DS.gapInsets(l: 4, t: 6, r: 4),
                child: Text(
                  about ? '${v.text.length}/$max' : SocialStringsA.nameRule,
                  textAlign: about ? TextAlign.right : TextAlign.left,
                  style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, height: 1.4, letterSpacing: 0),
                ),
              );
            },
          ),
          if (about) ...[
            Gap.v(10),
            Wrap(
              spacing: DS.gh(8),
              runSpacing: DS.gv(8),
              children: [
                for (final e in widget.c.aboutExamples)
                  Tap3D(
                    onTap: () => _addLine(e),
                    label: e,
                    exclude: true,
                    child: Container(
                      padding: DS.sym(h: 12, v: 6),
                      decoration: BoxDecoration(color: Form3D.fill, borderRadius: DS.circular(14)),
                      child: Text('+ $e', style: Ink3D.text(13, FontWeight.w500, Ink3D.sub, letterSpacing: 0)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PicksSheet extends StatelessWidget {
  const _PicksSheet({required this.c, required this.skills});

  final EditProfileController c;
  final bool skills;

  @override
  Widget build(BuildContext context) {
    return Sheet3D(
      tone: ProfileLook.tone,
      title: skills ? ProfileStrings.skillsRow : ProfileStrings.interestsRow,
      size: SheetSize.list,
      footer: EditProfileSheets.done(context),
      child: ObxValue<RxList<String>>(
        (picked) => ChoiceTileGrid(
          children: [
            for (final v in skills ? c.skillOptions : c.interestOptions)
              ChoiceArtTile(
                key: ValueKey('${skills ? 'edit_skill' : 'edit_interest'}_$v'),
                label: v,
                art: skills ? SocialArtA.skill(v) : SocialArtA.interest(v),
                selected: picked.contains(v),
                onTap: () => skills ? c.toggleSkill(v) : c.toggleInterest(v),
              ),
          ],
        ),
        skills ? c.skills : c.interests,
      ),
    );
  }
}

class _PlacesSheet extends StatelessWidget {
  const _PlacesSheet({required this.c, required this.pick});

  final EditProfileController c;
  final Future<String?> Function(BuildContext) pick;

  Future<void> _add(BuildContext context) async {
    final p = await pick(context);
    if (p != null) c.addPlace(p);
  }

  @override
  Widget build(BuildContext context) {
    return Sheet3D(
      tone: ProfileLook.tone,
      title: ProfileStrings.placesRow,
      footer: EditProfileSheets.done(context),
      child: ObxValue<RxList<String>>(
        (places) => Wrap(
          spacing: DS.gh(8),
          runSpacing: DS.gv(8),
          children: [
            for (final pl in places) TagChip(text: pl, kind: TagKind.place, onRemove: () => places.remove(pl)),
            if (places.length < ProfileRules.placesMax) DashedAddChip(label: SocialStringsA.addPlace, onTap: () => _add(context)),
          ],
        ),
        c.places,
      ),
    );
  }
}
