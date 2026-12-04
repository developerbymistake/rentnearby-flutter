import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/widgets/small_pill.dart';
import '../profile/profile_look.dart';
import '../profile/profile_sections.dart';
import 'settings_strings.dart';

/// The small "Plus" tag of a Plus-only row for a free user (mock `.ptag`).
class RowPlusTag extends StatelessWidget {
  const RowPlusTag({super.key});

  static const Key tagKey = ValueKey('settings_plus_tag');

  @override
  Widget build(BuildContext context) => Container(
        key: tagKey,
        padding: DS.sym(h: 9, v: 2),
        decoration: BoxDecoration(color: ProfileLook.tagFill, borderRadius: DS.circular(10)),
        child: Text(SettingsStrings.plusTag, maxLines: 1, style: Ink3D.text(11, FontWeight.w700, ProfileLook.tagInk, letterSpacing: 0)),
      );
}

/// Sub-line of a settings row; a Plus-only row for a free user starts with the Plus tag.
class RowSubLine extends StatelessWidget {
  const RowSubLine({super.key, this.text, this.plusTag = false});

  final String? text;
  final bool plusTag;

  @override
  Widget build(BuildContext context) {
    final t = text;
    return Wrap(
      spacing: DS.gh(6),
      runSpacing: DS.gv(2),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (plusTag) const RowPlusTag(),
        if (t != null && t.isNotEmpty) Text(t, style: Ink3D.text(13, FontWeight.w400, Ink3D.grey, letterSpacing: 0, height: 1.35)),
      ],
    );
  }
}

class SettingsPlusCard extends StatelessWidget {
  const SettingsPlusCard({super.key, required this.title, required this.line, required this.action, required this.onTap});

  final String title;
  final String line;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: 20, t: 12, r: 20),
        child: Tap3D(
          onTap: onTap,
          label: '$title. $line. $action',
          exclude: true,
          child: Container(
            key: ProfilePlusCard.cardKey,
            width: double.infinity,
            padding: DS.all(16),
            decoration: BoxDecoration(
              gradient: ProfileLook.plusGradient,
              borderRadius: DS.circular(ProfileLook.cardRadius),
              boxShadow: ProfileLook.plusShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const ExcludeSemantics(child: Art3D(asset: ListingArt.crown, size: 52, shadowAlpha: 0.4)),
                    Gap.h(12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: Ink3D.text(17, FontWeight.w700, ProfileLook.gold, letterSpacing: 0)),
                          Gap.v(3),
                          Text(line, style: Ink3D.text(12, FontWeight.w400, DesignColors.onPrimary.withValues(alpha: Alpha.v92), height: 1.4, letterSpacing: 0)),
                        ],
                      ),
                    ),
                  ],
                ),
                Gap.v(12),
                Container(
                  constraints: BoxConstraints(minHeight: DS.s(KitMetrics.touch)),
                  padding: DS.sym(h: 16, v: 8),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: ProfileLook.gold, borderRadius: DS.circular(24)),
                  child: Text(action, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w700, ProfileLook.plusNavy, letterSpacing: 0)),
                ),
              ],
            ),
          ),
        ),
      );
}

class SettingsLoadError extends StatelessWidget {
  const SettingsLoadError({super.key, required this.title, required this.retryLabel, required this.onRetry});

  final String title;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.sym(h: 18, v: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w600, Ink3D.title, height: 1.4, letterSpacing: 0)),
            Gap.v(10),
            IntrinsicWidth(child: SmallPill(label: retryLabel, onTap: onRetry, kind: SmallPillKind.indigo, tall: true)),
          ],
        ),
      );
}
