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
  static List<BoxShadow> get ringShadow => DS.shadows(const [BoxShadow(color: Color(0x4D5C5EDD), offset: Offset(0, 10), blurRadius: 22)]);

  // Level chip (`.lvl2`).
  static const Color levelFill = Color(0xFFFFF1CF);
  static const Color levelInk = Color(0xFF9A6A00);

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
  static const Color tagInk = Color(0xFF2633C5);

  // Guideline card with the money rule (`.gc.rd`).
  static const Color dangerFill = Color(0xFFFFF6F7);
  static const Color dangerLine = Color(0xFFF2B8BD);
  static const Color dangerInk = Color(0xFFA32F39);

  // Draft line on legal pages (`.draft`).
  static const Color draftFill = Color(0xFFFFF4D6);
  static const Color draftInk = Color(0xFF7A5600);

  static List<BoxShadow> get cardShadow => DS.shadows(const [BoxShadow(color: Color(0x1A3C4696), offset: Offset(0, 5), blurRadius: 14)]);
  static List<BoxShadow> get tileShadow => DS.shadows(const [BoxShadow(color: Color(0x243C4696), offset: Offset(0, 8), blurRadius: 18)]);
  static List<BoxShadow> fabGlow(ListingTone t) => DS.shadows([BoxShadow(color: t.g2.withValues(alpha: 0.45), offset: const Offset(0, 10), blurRadius: 22)]);

  static const double fab = 56;
  static const double avatarRow = 50;
  static const double ringP1 = 136;
  static const double ringEdit = 100;
}
