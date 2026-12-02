import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../buddy/shared/widgets/buddy_avatar.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';

/// Cover of the page (mock `.cv2` / `.cvE`): tone gradient at 160 degrees, 3D art 170 (+ camping 96 for a plan).
class OutingCover extends StatelessWidget {
  const OutingCover({super.key, required this.kind, required this.height, this.muted = false});

  final OutingKind kind;
  final double height;
  final bool muted;

  static LinearGradient gradientOf(ListingTone t) => LinearGradient(
        begin: const Alignment(-0.35, -1),
        end: const Alignment(0.35, 1),
        stops: const [0, 0.65, 1],
        colors: [Color.lerp(Colors.white, t.g2, 0.55)!, t.g2, Color.lerp(t.g2, Colors.black, 0.22)!],
      );

  static LinearGradient get skeletonGradient => LinearGradient(
        begin: const Alignment(-0.35, -1),
        end: const Alignment(0.35, 1),
        colors: [Color.lerp(Colors.white, Ink3D.hint, 0.22)!, Color.lerp(Colors.white, Ink3D.hint, 0.36)!],
      );

  @override
  Widget build(BuildContext context) {
    final event = kind == OutingKind.event;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: muted ? skeletonGradient : gradientOf(OutingLook.tone(kind))),
          child: muted
              ? const SizedBox.expand()
              : Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      right: DS.s(14),
                      bottom: height * 0.12,
                      child: RepaintBoundary(
                        child: Art3D(asset: event ? ListingArt.ferrisWheel : ListingArt.mountain, size: OutingLook.coverArt, shadowOffset: const Offset(6, 10), shadowBlur: 8, shadowAlpha: 0.3),
                      ),
                    ),
                    if (!event)
                      Positioned(
                        right: DS.s(130),
                        bottom: height * 0.02,
                        child: RepaintBoundary(
                          child: Art3D(asset: ListingArt.camping, size: OutingLook.coverArtSmall, shadowOffset: const Offset(5, 8), shadowBlur: 6, shadowAlpha: 0.3),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Creator photo on the cover (mock `.me`: 62, white ring 3).
class CreatorBadge extends StatelessWidget {
  const CreatorBadge({super.key, required this.owner});

  final PersonLite owner;

  @override
  Widget build(BuildContext context) => Semantics(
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
    final size = DS.s(38);
    final b = badge;
    return Semantics(
      button: true,
      label: b > 0 ? '$label, $b' : label,
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: SizedBox(
          width: DS.s(44),
          height: DS.s(44),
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
                    boxShadow: solid ? DS.shadows(Ink3D.softShadow) : null,
                  ),
                  child: Icon(icon, size: DS.s(20), color: solid ? Ink3D.title : Colors.white),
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
            ...actions(on),
          ],
        ),
      ),
    );
  }
}
