import 'package:flutter/material.dart';

import '../../../../design/design.dart';

// Tokens of the profile, friends and settings frames (profile_settings_mock.html CSS; sizes are design units through DS).
// The only raw colours of this lane live here.
abstract final class ProfileLook {
  static ListingTone get tone => ListingTone.indigo;

  static const String friendsArt = 'assets/images/design/hub/buddies.png';

  // Eye pill (`.eye`) and the Plus banner (`.plusb`, `.hero2`).
  static const Color dark = Color(0xFF17262A);
  static const Color plusDeep = Color(0xFF171B3F);
  static const Color plusNavy = Color(0xFF2B2F6B);
  static const Color gold = Color(0xFFFFD66B);
  static const LinearGradient plusGradient = LinearGradient(colors: [plusNavy, plusDeep], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static List<BoxShadow> get plusShadow => DS.shadows(const [BoxShadow(color: Color(0x66171B3F), offset: Offset(0, 10), blurRadius: 22)]);

  // Profile views lock (`.pvt .lk2`).
  static const LinearGradient lockGradient = LinearGradient(colors: [Color(0xFFF3D36B), Color(0xFFC9A227)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const Color nameBar = Color(0x8CFFFFFF);
  static const LinearGradient photoShade = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.4, 1], colors: [Color(0x00000000), Color(0x99000000)]);

  // Request-limit banner (`.limb`).
  static const LinearGradient limitGradient = LinearGradient(colors: [Color(0xFFE0525C), Color(0xFF8E5BD8)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static List<BoxShadow> get limitShadow => DS.shadows(const [BoxShadow(color: Color(0x4D8E5BD8), offset: Offset(0, 8), blurRadius: 16)]);

  // Completion ring (`.ring`, `.pc`).
  static const Color ringDone = Color(0xFF2E9E5B);
  static const Color ringTrack = Color(0xFFD9DCF3);
  static List<BoxShadow> get ringShadow => DS.shadows([BoxShadow(color: ListingPalette.indigo.shadow.withValues(alpha: Alpha.v30), offset: const Offset(0, 10), blurRadius: 22)]);

  // Photo cover of the own profile (Option A `.pr-cover`) and the level chip on it.
  static const LinearGradient coverGradient = LinearGradient(colors: [Color(0xFF2F6FE0), Color(0xFF0F2159)], begin: Alignment.topCenter, end: Alignment.bottomCenter);
  static const RadialGradient coverGlow = RadialGradient(center: Alignment(0.4, -0.6), radius: 0.9, colors: [Color(0xFF7FB0FF), Color(0x007FB0FF)]);
  static const List<Shadow> coverTextShadow = [Shadow(color: Color(0x4D000000), offset: Offset(0, 2), blurRadius: 8)];
  static const Color levelFill = Color(0x33FFFFFF);
  static const double coverHeight = 330;
  static const double statsOverlap = 34;

  // White cards, progress bar, Plus banner and the two tiles of Option A.
  static List<BoxShadow> get statsShadow => DS.shadows(const [BoxShadow(color: Color(0x2E1E3A8A), offset: Offset(1.1, 6), blurRadius: 18)]);
  static const Color divider = Color(0xFFEEF0F6);
  static const Color progressTrack = Color(0xFFE6EEFD);
  static const LinearGradient progressFill = LinearGradient(colors: [Color(0xFFFF5C8A), Color(0xFFFF9F43), Color(0xFFFFD23F), Color(0xFF2DBE74)]);
  static const LinearGradient plusCardGradient = LinearGradient(colors: [Color(0xFF17213F), Color(0xFF2A3A72)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const LinearGradient tripsTile = LinearGradient(colors: [Color(0xFFEEF4FF), Color(0xFFD9E6FF)], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static final LinearGradient ridesTile = LinearGradient(colors: [ListingPalette.coral.tint, ListingPalette.coral.page], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static const LinearGradient eventsTile = LinearGradient(colors: [Color(0xFFFFF6EA), Color(0xFFFFE0B8)], begin: Alignment.topLeft, end: Alignment.bottomRight);

  // Edit rows (`.edr .add`, `.edr .pl`).
  static const Color addFill = Color(0xFFE7F6EC);
  static const Color addInk = Color(0xFF2E9E5B);
  static const Color pctFill = Color(0xFFFFEBD9);
  static const Color pctInk = Color(0xFFC46A12);
  static const Color rowIconFill = Color(0xFFEEF0FB);

  // Friend button pending (`.fbtn.pend`) and the Plus tag of a row (`.ptag`).
  static const Color pendingFill = Color(0xFFD9DBE6);
  static const Color pendingInk = Color(0xFF6B7088);
  static const Color tagFill = Color(0xFFEEF0FB);
  static const Color tagInk = DesignColors.brandNavy;

  // Guideline card with the money rule (`.gc.rd`).
  static const Color dangerFill = Color(0xFFFFF6F7);
  static const Color dangerLine = Color(0xFFF2B8BD);
  static const Color dangerInk = Color(0xFFA32F39);

  static List<BoxShadow> get cardShadow => DS.shadows(const [BoxShadow(color: Color(0x2E3A5160), offset: Offset(1.1, 1.1), blurRadius: 10)]);
  static const double cardRadius = 22;
  static const Color chipFill = Color(0xFFEFF6FF);
  static List<BoxShadow> get tileShadow => DS.shadows(const [BoxShadow(color: Color(0x243C4696), offset: Offset(0, 8), blurRadius: 18)]);
  static List<BoxShadow> fabGlow(ListingTone t) => DS.shadows([BoxShadow(color: t.g2.withValues(alpha: Alpha.v45), offset: const Offset(0, 10), blurRadius: 22)]);

  static const double fab = 56;
  static const double headerPill = ControlSizes.smallPill;
  static const double headerPillFont = 13;
  static const double avatarRow = 58;
  static const double ringEdit = 100;
}
