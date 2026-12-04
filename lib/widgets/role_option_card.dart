import 'package:flutter/material.dart';
import 'package:iconsax/iconsax.dart';
import '../config/user_roles.dart';
import '../design/design.dart';
import '../design/extra/account_kit.dart';
import '../design/extra/ext_auth.dart';
import '../models/role_model.dart';

class RoleVisuals {
  const RoleVisuals._();

  static const String _dir = 'assets/images/design/travel3d/';

  static const LinearGradient seekerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [TravelPalette.skyStart, TravelPalette.skyEnd],
  );

  static const LinearGradient stayGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [TravelPalette.sunriseStart, TravelPalette.sunriseEnd],
  );

  static const LinearGradient taxiGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [TravelPalette.roseStart, TravelPalette.roseEnd],
  );

  static IconData icon(String key) => switch (key) {
        UserRoleKeys.stayOwner => Iconsax.building_4,
        UserRoleKeys.taxiDriver => Iconsax.car,
        _ => Iconsax.search_normal,
      };

  static String iconAsset(String key) => switch (key) {
        UserRoleKeys.stayOwner => '${_dir}camping.png',
        UserRoleKeys.taxiDriver => 'assets/images/design/hub/yellow_taxi.png',
        _ => '${_dir}luggage.png',
      };

  static Color start(String key) => switch (key) {
        UserRoleKeys.stayOwner => TravelPalette.sunriseStart,
        UserRoleKeys.taxiDriver => TravelPalette.roseStart,
        _ => TravelPalette.skyStart,
      };

  static Color end(String key) => switch (key) {
        UserRoleKeys.stayOwner => TravelPalette.sunriseEnd,
        UserRoleKeys.taxiDriver => TravelPalette.roseEnd,
        _ => TravelPalette.skyEnd,
      };

  static LinearGradient gradient(String key) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [start(key), end(key)],
      );

  static Color accent(String key) => switch (key) {
        UserRoleKeys.stayOwner => TravelPalette.sunriseStart,
        UserRoleKeys.taxiDriver => TravelPalette.roseEnd,
        _ => TravelPalette.skyEnd,
      };

  static String displayName(String key) => switch (key) {
        UserRoleKeys.stayOwner => 'Stay Owner',
        UserRoleKeys.taxiDriver => 'Taxi Driver',
        _ => 'Traveller',
      };
}

class RoleOptionCard extends StatelessWidget {
  final RoleModel role;
  final bool selected;
  final bool isCurrent;
  final VoidCallback? onTap;

  final bool onboarding;

  const RoleOptionCard({
    super.key,
    this.onboarding = false,
    required this.role,
    this.selected = false,
    this.isCurrent = false,
    this.onTap,
  });

  static KitTone toneOf(String key) => switch (key) {
        UserRoleKeys.stayOwner => KitTone.stayOwner,
        UserRoleKeys.taxiDriver => KitTone.taxiDriver,
        _ => KitTone.seeker,
      };

  static ListingTone listingToneOf(String key) => switch (key) {
        UserRoleKeys.stayOwner => ListingTone.forest,
        UserRoleKeys.taxiDriver => ListingTone.coral,
        _ => ListingTone.indigo,
      };

  @override
  Widget build(BuildContext context) {
    if (onboarding) return _OnbRoleCard(role: role, selected: selected, onTap: onTap);
    return AuthRoleCard(
      tone: listingToneOf(role.key),
      art: RoleVisuals.iconAsset(role.key),
      title: role.name,
      description: role.description,
      selected: selected,
      badge: isCurrent && !selected ? 'CURRENT' : null,
      dimmed: isCurrent && !selected,
      onTap: onTap,
    );
  }
}

class _OnbRoleCard extends StatelessWidget {
  const _OnbRoleCard({required this.role, required this.selected, required this.onTap});

  final RoleModel role;
  final bool selected;
  final VoidCallback? onTap;

  static const Color _shadow = Color(0x593A5160);
  static const Color _halo = Color(0x33FFFFFF);

  @override
  Widget build(BuildContext context) {
    final tone = RoleOptionCard.listingToneOf(role.key);
    final seeker = identical(tone, ListingTone.indigo);
    return Tap3D(
      onTap: onTap,
      label: '${role.name}. ${role.description}',
      selected: selected,
      exclude: true,
      child: Container(
        padding: DS.sym(h: 14, v: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: seeker ? [tone.g2, tone.g1] : [tone.g1, tone.g2],
          ),
          borderRadius: DS.circular(22),
          boxShadow: DS.shadows(const [BoxShadow(color: _shadow, offset: Offset(1.1, 4), blurRadius: 8)]),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -DS.s(6),
              top: -DS.s(6),
              child: Container(
                width: DS.s(90),
                height: DS.s(90),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: _halo),
              ),
            ),
            Row(
              children: [
                ExcludeSemantics(child: Image.asset(RoleVisuals.iconAsset(role.key), width: DS.s(78), height: DS.s(78), fit: BoxFit.contain)),
                Gap.h(14),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(role.name, style: Ink3D.text(16, FontWeight.w700, Colors.white, letterSpacing: 0)),
                      Text(role.description, style: Ink3D.text(11.5, FontWeight.w500, Colors.white, height: 1.35, letterSpacing: 0)),
                    ],
                  ),
                ),
                if (selected) ...[
                  Gap.h(10),
                  Container(
                    width: DS.s(26),
                    height: DS.s(26),
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    child: Icon(Icons.check_rounded, size: DS.s(18), color: OnbLook.navy),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class RoleLoadError extends StatelessWidget {
  final VoidCallback onRetry;

  /// Bare art and button (role change and correction pages) instead of the onboarding card.
  final bool plain;

  const RoleLoadError({super.key, required this.onRetry, this.plain = false});

  @override
  Widget build(BuildContext context) {
    if (plain) {
      return PlainStateBlock(art: ListingArt.compass, title: 'Could not load roles.', actionLabel: 'Retry', onAction: onRetry);
    }
    return AuthStateCard(
      tone: ListingTone.indigo,
      art: ListingArt.compass,
      title: 'Could not load roles.',
      actionLabel: 'Retry',
      onAction: onRetry,
    );
  }
}
