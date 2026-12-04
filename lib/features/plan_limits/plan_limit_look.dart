import 'package:flutter/material.dart';

import '../../design/design.dart';

enum PlanNoteTone { amber, red, grey }

// Tokens of the subscription frames (profile_settings_mock S1-S9, L1-L11); the only raw colours of this lane.
abstract final class PlanLimitLook {
  static const ListingTone plus = ListingTone(g1: Color(0xFF2B2F6B), g2: Color(0xFF171B3F), shadow: Color(0x66171B3F), haloBase: Color(0xFF171B3F), text: Color(0xFF2B2F6B));
  static const ListingTone cancelled = ListingTone(g1: Color(0xFFB7791F), g2: Color(0xFF7A5200), shadow: Color(0x667A5200), haloBase: Color(0xFF7A5200), text: Color(0xFF7A5200));
  static const ListingTone ended = ListingTone(g1: Color(0xFF7C84B4), g2: Color(0xFF4B5280), shadow: Color(0x664B5280), haloBase: Color(0xFF4B5280), text: Color(0xFF4B5280));
  static const ListingTone issue = ListingTone(g1: Color(0xFFC23B45), g2: Color(0xFF8C2630), shadow: Color(0x668C2630), haloBase: Color(0xFF8C2630), text: Color(0xFF8C2630));
  static const ListingTone lockedCard = ListingTone(g1: Color(0xFF9AA1C7), g2: Color(0xFF7C84B4), shadow: Color(0x4D505682), haloBase: Color(0xFF7C84B4), text: Color(0xFF4B5280));

  static ListingTone get action => ListingTone.indigo;

  // Plans & Billing cards of the Seeker (mock lf3): the dark offer card and the current-plan card per state.
  static const LinearGradient billingHero = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF131A3A), Color(0xFF2A3466)]);
  static const LinearGradient billingOver = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF59617F), Color(0xFF7E86A6)]);
  static const LinearGradient billingIssue = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFB4531F), Color(0xFFE08A2F)]);
  static const Color flatBorder = Color(0xFFE3E8F5);

  static const Color gold = Color(0xFFFFD66B);
  static const Color goldCell = Color(0xFFFFF8DE);
  static const Color goldHead = Color(0xFFB28A00);
  static const Color link = DesignColors.brandNavy;
  static const Color copy = Color(0xFF5E6E75);
  static const Color label = Color(0xFF4A5A61);
  static const Color muted = Color(0xFF767676);
  static const Color fine = Color(0xFF8A93A0);
  static const Color barTrack = Color(0xFFE6E8F5);
  static const Color barFull = Color(0xFFE0525C);
  static const Color hairline = Color(0xFFF0F1F8);
  static const Color amberFill = Color(0xFFFFF4D6);
  static const Color amberInk = Color(0xFF7A5600);
  static const Color redFill = Color(0xFFFDEEEF);
  static const Color redInk = Color(0xFFA32F39);
  static const Color greyFill = Color(0xFFEEF0F8);
  static const Color greyInk = Color(0xFF4A5A61);
  static const Color deleteInk = Color(0xFFC23B45);
  static const Color deleteRing = Color(0xFFF2B8BD);
  static const Color iconTile = Color(0xFFE9EAF3);
  static const Color onDark = Color(0x40FFFFFF);
  static const Color paid = Color(0xFF2E9E5B);
  static const Color refunded = Color(0xFFC46A12);

  static Color noteFill(PlanNoteTone t) => switch (t) {
        PlanNoteTone.amber => amberFill,
        PlanNoteTone.red => redFill,
        PlanNoteTone.grey => greyFill,
      };

  static Color noteInk(PlanNoteTone t) => switch (t) {
        PlanNoteTone.amber => amberInk,
        PlanNoteTone.red => redInk,
        PlanNoteTone.grey => greyInk,
      };

  static Color stripAction(PlanNoteTone t) => t == PlanNoteTone.red ? redInk : link;

  static List<BoxShadow> get softCard => DS.shadows(const [BoxShadow(color: Color(0x2E3A5160), offset: Offset(1.1, 1.1), blurRadius: 10)]);
  static List<BoxShadow> get lockedShadow => DS.shadows(const [BoxShadow(color: Color(0x4D505682), offset: Offset(0, 8), blurRadius: 16)]);
  static List<BoxShadow> glow(ListingTone t) => DS.shadows([BoxShadow(color: t.shadow, offset: const Offset(0, 12), blurRadius: 24)]);

  static BorderRadius notched(double notch) => DS.br(BorderRadius.only(
        topLeft: const Radius.circular(8),
        topRight: Radius.circular(notch),
        bottomLeft: const Radius.circular(8),
        bottomRight: const Radius.circular(8),
      ));
}
