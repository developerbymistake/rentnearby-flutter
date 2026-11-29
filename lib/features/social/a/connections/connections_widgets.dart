import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_avatar.dart';
import '../../shared/social_models.dart';
import '../../shared/social_strings.dart';
import '../widgets/social_chips_a.dart';

/// One person row of the Followers, Close friends and Follow requests pages (mock frames 2-4).
class ConnectionRow extends StatelessWidget {
  const ConnectionRow({super.key, required this.person, this.line, this.trailing, this.star = false, this.onTap, this.onMenu});

  final SocialPerson person;
  final String? line;
  final Widget? trailing;
  final bool star;
  final VoidCallback? onTap;
  final VoidCallback? onMenu;

  static const Key starKey = ValueKey('connection_row_star');

  @override
  Widget build(BuildContext context) {
    final username = person.username ?? '';
    final relation = line ?? '';
    final menu = onMenu;
    final body = Padding(
      padding: DS.insets(l: 18, t: 12, r: menu == null ? 16 : 4, b: 12),
      child: Row(
        children: [
          BuddyAvatar(initial: person.initial, seed: person.userId, size: BuddyAvatarSize.md, photoUrl: person.photoUrl),
          Gap.h(14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(person.shortName, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                if (username.isNotEmpty)
                  Text(username, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                if (relation.isNotEmpty)
                  Text(relation, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w400, Form3D.hint, letterSpacing: 0)),
              ],
            ),
          ),
          if (star) ...[
            Gap.h(8),
            Icon(Icons.star_rounded, key: starKey, size: DS.s(20), color: BuddyLook.green.g2),
          ],
          if (trailing != null) ...[Gap.h(10), trailing!],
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
  }
}

/// Small neutral pill on the right of a row (Remove, Cancel).
class RowPill extends StatelessWidget {
  const RowPill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => WhitePillButton(
        tone: ListingTone.indigo,
        label: label,
        neutral: true,
        height: SocialButtonsA.smallHeight,
        fontSize: SocialButtonsA.smallFont,
        expand: false,
        onTap: onTap,
      );
}

/// Round icon button for the page header (search).
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: label,
        exclude: true,
        child: SizedBox(
          width: DS.s(KitMetrics.touch),
          height: DS.s(KitMetrics.touch),
          child: Center(
            child: Container(
              width: DS.s(40),
              height: DS.s(40),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DesignColors.whiteSoft,
                border: Border.all(color: DesignColors.tint(DesignColors.surface, Alpha.half)),
              ),
              child: Icon(icon, size: DS.s(22), color: DesignColors.textInverse),
            ),
          ),
        ),
      );
}
