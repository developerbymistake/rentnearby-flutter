import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import 'profile_look.dart';
import 'profile_strings.dart';

/// A profile without a language or with fewer than 2 photos gets one card with one button.
class ProfileNudgeCard extends StatelessWidget {
  const ProfileNudgeCard({super.key, required this.languages, required this.photos, required this.onAdd});

  final int languages;
  final int photos;
  final VoidCallback onAdd;

  static const Key cardKey = ValueKey('profile_nudge_card');
  static const Key addKey = ValueKey('profile_nudge_add');

  static bool needed({required int languages, required int photos}) =>
      languages < 1 || photos < 2;

  /// Names only what is missing.
  static String titleFor({required int languages, required int photos}) {
    if (languages >= 1) return ProfileStrings.nudgePhotosTitle;
    return photos >= 2 ? ProfileStrings.nudgeLanguagesTitle : ProfileStrings.nudgeTitle;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cardKey,
      margin: DS.gapInsets(l: 20, t: 12, r: 20),
      padding: DS.sym(h: 14, v: 12),
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.circular(ProfileLook.cardRadius),
        boxShadow: ProfileLook.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: DS.s(52),
                height: DS.s(52),
                decoration: BoxDecoration(
                  gradient: ProfileLook.nudgeTile,
                  borderRadius: DS.circular(16),
                ),
                alignment: Alignment.center,
                child: const ExcludeSemantics(
                  child: Art3D(
                    asset: ListingArt.camera,
                    size: 36,
                    shadowBlur: 4,
                    shadowOffset: Offset(2, 4),
                  ),
                ),
              ),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titleFor(languages: languages, photos: photos),
                      maxLines: 2,
                      style: Ink3D.text(
                        14,
                        FontWeight.w700,
                        Ink3D.title,
                        letterSpacing: 0,
                      ),
                    ),
                    Gap.v(2),
                    Text(
                      ProfileStrings.nudgeLine,
                      maxLines: 2,
                      style: Ink3D.text(
                        12,
                        FontWeight.w400,
                        Ink3D.sub,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Gap.v(12),
          GradientPillButton(
            key: addKey,
            tone: ProfileLook.tone,
            label: ProfileStrings.nudgeAction,
            onTap: onAdd,
          ),
        ],
      ),
    );
  }
}
