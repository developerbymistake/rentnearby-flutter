import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../buddy/shared/widgets/buddy_avatar.dart';
import '../../outings/models/outing_models.dart';
import '../../social/a/profile/profile_look.dart';
import '../../social/shared/social_strings.dart';
import 'plus_crown.dart';

/// One person card of the friends pages (mock `.frw`): photo, the name with the Plus crown (no age), a grey line and the row actions. The actions
/// move under the name on a narrow row or with large text, so nothing is clipped at 320 dp or text 1.3.
class FriendRow extends StatelessWidget {
  const FriendRow({super.key, required this.person, this.line, this.actions = const [], this.onTap, this.onMenu});

  final PersonLite person;
  final String? line;
  final List<Widget> actions;
  final VoidCallback? onTap;
  final VoidCallback? onMenu;

  static const double stackBelow = 340;
  static const double stackScale = 1.15;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final sub = line ?? person.homeCity ?? '';
    return Container(
      margin: DS.gapInsets(l: 20, r: 20, b: 10),
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(ProfileLook.cardRadius), boxShadow: ProfileLook.cardShadow),
      child: LayoutBuilder(builder: (context, box) {
        // Two buttons never share the line with the name: they would cut it.
        final stack = actions.isNotEmpty && (actions.length > 1 || box.maxWidth < DS.s(stackBelow) || scale > stackScale);
        final fill = actions.length > 1 && box.maxWidth >= DS.s(stackBelow) && scale <= stackScale;
        final text = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(person.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                ),
                if (person.plus) ...[Gap.h(4), PlusCrown(show: person.plus, size: 18)],
              ],
            ),
            if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
            if (stack) ...[
              Gap.v(10),
              if (fill)
                Row(children: [for (var i = 0; i < actions.length; i++) ...[if (i > 0) Gap.h(10), Expanded(child: actions[i])]])
              else
                Wrap(spacing: DS.gh(8), runSpacing: DS.gv(8), children: actions),
            ],
          ],
        );
        final menu = onMenu;
        final body = Padding(
          padding: DS.insets(l: 14, t: 12, r: menu == null ? 14 : 4, b: 12),
          child: Row(
            crossAxisAlignment: stack ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              SizedBox.square(
                dimension: DS.s(ProfileLook.avatarRow),
                child: FittedBox(child: BuddyAvatar(initial: person.initial, seed: person.userId, photoUrl: person.photoUrl)),
              ),
              Gap.h(12),
              Expanded(child: text),
              if (!stack && actions.isNotEmpty) ...[
                Gap.h(8),
                Row(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < actions.length; i++) ...[if (i > 0) Gap.h(8), actions[i]]]),
              ],
              if (menu != null)
                Tap3D(
                  onTap: menu,
                  label: '${SocialStrings.report} / ${SocialStrings.block}',
                  exclude: true,
                  child: SizedBox(
                    width: DS.s(KitMetrics.touch),
                    height: DS.s(KitMetrics.touch),
                    child: Icon(Icons.more_vert_rounded, size: DS.s(22), color: Form3D.hint),
                  ),
                ),
            ],
          ),
        );
        return onTap == null ? body : Tap3D(onTap: onTap, label: person.name, child: body);
      }),
    );
  }
}

enum RowPillLook { primary, neutral, outline }

/// Small pill on a row (mock `.ab i`, `.mg`): Accept = gradient, Decline / Withdraw = grey, Message = outline.
class RowPill extends StatelessWidget {
  const RowPill({super.key, required this.label, required this.onTap, this.look = RowPillLook.primary});

  final String label;
  final VoidCallback? onTap;
  final RowPillLook look;

  static const double height = ControlSizes.smallPill;
  static const double font = 13;

  @override
  Widget build(BuildContext context) {
    final tone = ProfileLook.tone;
    return switch (look) {
      RowPillLook.primary => GradientPillButton(tone: tone, label: label, onTap: onTap, height: height, fontSize: font, expand: false),
      RowPillLook.neutral => WhitePillButton(tone: tone, label: label, onTap: onTap, neutral: true, height: height, fontSize: font, expand: false),
      RowPillLook.outline => WhitePillButton(tone: tone, label: label, onTap: onTap, height: height, fontSize: font, expand: false),
    };
  }
}
