import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/profile_avatar.dart';
import '../../buddy/shared/buddy_look.dart';

/// A person's photo filling a box (P4 hero, PV2 cards); no photo = the person's avatar gradient with a large soft initial.
class PersonPhoto extends StatelessWidget {
  const PersonPhoto({super.key, required this.seed, required this.initial, this.photoUrl, this.initialSize = 150});

  final String seed;
  final String initial;
  final String? photoUrl;
  final double initialSize;

  @override
  Widget build(BuildContext context) {
    final fallback = DecoratedBox(
      decoration: BoxDecoration(gradient: BuddyLook.avatarGradient(seed)),
      child: Center(
        child: ExcludeSemantics(
          child: Text(
            initial,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: Ink3D.text(initialSize, FontWeight.w700, DesignColors.onPrimary.withValues(alpha: Alpha.v55), letterSpacing: 0),
          ),
        ),
      ),
    );
    final src = ProfileAvatar.usable(photoUrl);
    if (src == null) return fallback;
    return LayoutBuilder(builder: (context, box) {
      final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
      final w = box.maxWidth.isFinite ? box.maxWidth : DS.s(400);
      return CachedNetworkImage(
        imageUrl: src,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
        memCacheWidth: ProfileAvatar.decodeWidth(w, dpr),
        fadeInDuration: ProfileAvatar.fadeIn,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      );
    });
  }
}
