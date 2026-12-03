import 'package:flutter/material.dart';

import '../../../design/design.dart';

/// Empty tab of the Friends page (mock frames 1b and 2b): the tab icon in a white circle, a title, one line, one button.
class FriendsHubEmpty extends StatelessWidget {
  const FriendsHubEmpty({super.key, required this.icon, required this.title, required this.line, this.actionLabel, this.onAction});

  final IconData icon;
  final String title;
  final String line;
  final String? actionLabel;
  final VoidCallback? onAction;

  static const Key actionKey = ValueKey('friends_empty_action');

  @override
  Widget build(BuildContext context) {
    final action = actionLabel;
    return Padding(
      padding: DS.gapInsets(l: 28, t: 56, r: 28, b: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: DS.s(92),
            height: DS.s(92),
            decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow)),
            child: Icon(icon, size: DS.s(40), color: DesignColors.brandRoyal),
          ),
          Gap.v(16),
          Text(title, textAlign: TextAlign.center, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
          Gap.v(6),
          Text(line, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
          if (action != null) ...[
            Gap.v(18),
            GradientPillButton(key: actionKey, tone: ListingTone.indigo, label: action, onTap: onAction, expand: false),
          ],
        ],
      ),
    );
  }
}
