import 'package:cached_network_image/cached_network_image.dart';
import '../../../trip/data/trip_city_catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/widgets/buddy_avatar.dart';
import '../../../social/shared/widgets/social_avatar_stack.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';

/// Cover of a plan or event: the photo of [photoUrl], else the city's photo, else [fallback] (the drawn mountains).
class OutingCover extends StatelessWidget {
  const OutingCover({super.key, required this.kind, required this.height, this.muted = false, this.cityKey, this.photoUrl, this.fallback, this.loaded, this.memCacheWidth});

  final int? cityKey;

  final String? photoUrl;

  final Widget? fallback;

  /// Wraps a photo that really loaded, never the fallback.
  final Widget Function(BuildContext context, Widget photo)? loaded;

  final int? memCacheWidth;

  final OutingKind kind;
  final double height;
  final bool muted;

  static LinearGradient gradientOf(ListingTone t) => LinearGradient(
        begin: const Alignment(-0.35, -1),
        end: const Alignment(0.35, 1),
        stops: const [0, 0.65, 1],
        colors: [Color.lerp(Colors.white, t.g2, 0.55)!, t.g2, Color.lerp(t.g2, Colors.black, 0.22)!],
      );

  static String? _cityPhoto(int key) {
    final city = (TripCityCatalog.to..warmFromDisk()).byKey(key);
    final url = city?.coverUrl?.isNotEmpty == true ? city!.coverUrl : city?.imageUrl;
    return url == null || url.isEmpty ? null : url;
  }

  static LinearGradient get skeletonGradient => LinearGradient(
        begin: const Alignment(-0.35, -1),
        end: const Alignment(0.35, 1),
        colors: [Color.lerp(Colors.white, Ink3D.hint, 0.22)!, Color.lerp(Colors.white, Ink3D.hint, 0.36)!],
      );

  @override
  Widget build(BuildContext context) {
    // The city's uploaded photo, else the drawn mountains: never an icon on the cover (owner 2026-12-03).
    final city = muted || cityKey == null ? null : _cityPhoto(cityKey!);
    final drawing = fallback ?? MountainScene(palette: MountainPalette.of('$cityKey'));
    final wrap = loaded;
    // imageBuilder hands out the provider without the decode size, so the size is put back here.
    Widget photo(String url, Widget Function() onError) => CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          memCacheWidth: memCacheWidth,
          imageBuilder: wrap == null
              ? null
              : (context, provider) => wrap(
                    context,
                    Image(image: ResizeImage.resizeIfNeeded(memCacheWidth, null, provider), fit: BoxFit.cover, width: double.infinity, height: double.infinity, gaplessPlayback: true),
                  ),
          placeholder: (_, _) => drawing,
          errorWidget: (_, _, _) => onError(),
        );
    Widget cityCover() => city == null ? drawing : photo(city, () => drawing);
    final spot = muted ? null : photoUrl;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: muted
            ? DecoratedBox(decoration: BoxDecoration(gradient: skeletonGradient))
            : spot == null
                ? cityCover()
                : photo(spot, cityCover),
      ),
    );
  }
}

/// Creator photo on the cover (mock `.me`: 62, white ring 3).
class CreatorBadge extends StatelessWidget {
  const CreatorBadge({super.key, required this.owner, this.onTap});

  final PersonLite owner;
  final VoidCallback? onTap;

  static const Key badgeKey = ValueKey('outing_creator_badge');

  @override
  Widget build(BuildContext context) {
    final badge = _badge();
    if (onTap == null) return badge;
    return Tap3D(key: badgeKey, onTap: onTap, label: owner.name, exclude: true, child: badge);
  }

  Widget _badge() => Semantics(
        label: owner.name,
        image: true,
        child: Container(
          padding: EdgeInsets.all(DS.s(3)),
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: DS.shadows([BoxShadow(color: Colors.black.withValues(alpha: Alpha.v30), offset: const Offset(0, 6), blurRadius: 14)]),
          ),
          child: SizedBox(
            width: DS.s(OutingLook.creatorAvatar - 6),
            height: DS.s(OutingLook.creatorAvatar - 6),
            child: FittedBox(child: BuddyAvatar(initial: owner.initial, seed: owner.userId.isEmpty ? owner.name : owner.userId, size: BuddyAvatarSize.lg, photoUrl: owner.photoUrl)),
          ),
        ),
      );
}

/// "+N" after a face stack.
class MoreFaces extends StatelessWidget {
  const MoreFaces({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Container(
        constraints: BoxConstraints(minWidth: DS.s(36), minHeight: DS.s(36)),
        padding: DS.sym(h: 6),
        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18), boxShadow: DS.shadows(Ink3D.softShadow)),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text('+$count', maxLines: 1, textScaler: TextScaler.noScaling, style: Ink3D.text(12.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
        ),
      );
}

/// Faces of the others going, beside the creator photo on the cover. The first preview face is the creator.
class CoverFaces extends StatelessWidget {
  const CoverFaces({super.key, required this.preview, required this.goingCount, this.onTap});

  final List<GoingPreview> preview;
  final int goingCount;
  final VoidCallback? onTap;

  static const int maxFaces = 3;
  static const Key facesKey = ValueKey('outing_cover_faces');

  @override
  Widget build(BuildContext context) {
    final others = preview.skip(1).take(maxFaces).toList();
    final more = goingCount - 1 - others.length;
    if (others.isEmpty && more <= 0) return const SizedBox.shrink();
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (others.isNotEmpty)
          SocialAvatarStack(photoUrls: [for (final p in others) p.photoUrl ?? ''], initials: [for (final p in others) p.initial], size: 36),
        if (more > 0) ...[if (others.isNotEmpty) Gap.h(4), MoreFaces(count: more)],
      ],
    );
    final label = OutingStrings.going(goingCount);
    if (onTap == null) return Semantics(key: facesKey, label: label, excludeSemantics: true, child: row);
    return Tap3D(key: facesKey, onTap: onTap, label: label, exclude: true, child: row);
  }
}

/// One round top-bar button (mock `.tb i`): dark glass on the cover, white with a shadow when the bar is solid.
class TopBarButton extends StatelessWidget {
  const TopBarButton({super.key, required this.icon, required this.label, required this.onTap, required this.solid, this.badge = 0});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool solid;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final size = HeaderButton3D.size;
    final b = badge;
    return Semantics(
      button: true,
      label: b > 0 ? '$label, $b' : label,
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: solid ? Colors.white : Ink3D.title.withValues(alpha: Alpha.v45),
                    boxShadow: solid ? DS.shadows(Ink3D.softShadow, scaled: false) : null,
                  ),
                  child: Icon(icon, size: icon == Icons.arrow_back_rounded ? HeaderButton3D.art : DS.s(24), color: solid ? Ink3D.title : Colors.white),
                ),
                if (b > 0)
                  Positioned(
                    right: DS.s(-4),
                    top: DS.s(-4),
                    child: Container(
                      constraints: BoxConstraints(minWidth: DS.s(OutingLook.badge), minHeight: DS.s(OutingLook.badge)),
                      padding: DS.sym(h: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: OutingLook.badgeFill, borderRadius: DS.circular(9)),
                      child: Text(b > 99 ? '99+' : '$b', textScaler: TextScaler.noScaling, style: Ink3D.text(10.5, FontWeight.w700, Colors.white, letterSpacing: 0)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sticky top bar (mock `.cv2 .tb` -> `.sbar`): see-through on the cover, solid after the cover scrolled away.
/// Only the bar rebuilds on scroll ([solid] is a ValueNotifier driven by the page scroll with hysteresis).
class OutingTopBar extends StatelessWidget {
  const OutingTopBar({super.key, required this.solid, required this.actions, required this.onBack});

  final ValueListenable<bool> solid;
  final List<Widget> Function(bool solid) actions;
  final VoidCallback onBack;

  static const Key backKey = ValueKey('outing_page_back');

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ValueListenableBuilder<bool>(
      valueListenable: solid,
      builder: (context, on, _) => AnimatedContainer(
        duration: KitMotion.reduce(context) ? Duration.zero : const Duration(milliseconds: 160),
        padding: EdgeInsets.fromLTRB(DS.s(14), top + DS.s(6), DS.s(14), DS.s(8)),
        decoration: BoxDecoration(
          color: on ? OutingLook.topBarSolid : Colors.transparent,
          boxShadow: on ? DS.shadows([BoxShadow(color: Colors.black.withValues(alpha: Alpha.hairline), offset: const Offset(0, 2), blurRadius: 10)]) : null,
        ),
        child: Row(
          children: [
            TopBarButton(key: backKey, icon: Icons.arrow_back_rounded, label: MaterialLocalizations.of(context).backButtonTooltip, onTap: onBack, solid: on),
            const Spacer(),
            for (final (i, a) in actions(on).indexed) ...[if (i > 0) Gap.h(8), a],
          ],
        ),
      ),
    );
  }
}
