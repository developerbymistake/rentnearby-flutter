import 'package:flutter/material.dart';

import '../../design/design.dart';
import '../trip/widgets/hub/hub_art.dart';
import 'models/outing_models.dart';

// Every size, shadow and colour token of the feature (mock CSS units = design units through DS; arch/05 section 7).
// The only raw colours of the feature live here.
abstract final class OutingLook {
  static ListingTone tone(OutingKind k) => switch (k) {
        OutingKind.plan => ListingTone.indigo,
        OutingKind.event => ListingTone.sunrise,
        OutingKind.ride => ListingTone.indigo,
      };
  static ListingTone get plan => ListingTone.indigo;
  static ListingTone get event => ListingTone.sunrise;
  static ListingTone get ride => ListingTone.indigo;
  static ListingTone get stays => ListingTone.indigo;

  static String art(OutingKind k) => switch (k) {
        OutingKind.plan => ListingArt.luggage,
        OutingKind.event => ListingArt.loudspeaker,
        OutingKind.ride => HubArt.motorcycle,
      };

  static LinearGradient pageGradient([ListingTone? t]) => FlowLook.pageGradient(t);

  static const double heroNotch = FlowLook.heroNotch;
  static const double cardNotch = FlowLook.cardNotch;
  static const double plainCardNotch = 34;
  static const double sheetRadius = CardRadius.sheetValue;
  static const double sectionRadius = 24;
  static const double coverMin = 200;
  static const double coverMax = 280;
  static const double coverShare = 0.32;
  static const double coverArt = 170;
  static const double coverArtSmall = 96;
  static const double creatorAvatar = 62;
  static const double factIcon = 38;
  static const double factIconRadius = 12;
  static const double fab = 56;
  static const double fabRound = 58;
  static const double topBar = 94;
  static const double mapCard = 120;
  static const double dayCell = 62;
  static const double badge = 18;

  static const Color factDate = Color(0xFFFFF1CF);
  static const Color factPlace = Color(0xFFDDEBFF);
  static const Color factPeople = Color(0xFFDDF3E4);

  static Color get requestsFill => ListingPalette.coral.tint;
  static Color get requestsInk => ListingPalette.coral.text;
  static Color get badgeFill => Form3D.error;
  static Color get topBarSolid => DesignColors.brandTint.withValues(alpha: Alpha.v97);

  static ListingPalette _palette(OutingKind k) => switch (k) {
        OutingKind.plan => ListingPalette.indigo,
        OutingKind.event => ListingPalette.sunrise,
        OutingKind.ride => ListingPalette.indigo,
      };
  static Color tagFill(OutingKind k) => _palette(k).button;
  static Color tagInk(OutingKind k) => _palette(k).text;

  /// Cover height in design units: 32% of the screen, kept between 200 and 280.
  static double coverHeight(BuildContext context) => DS.s((MediaQuery.sizeOf(context).height * coverShare / DS.size).clamp(coverMin, coverMax));

  static BorderRadius cardRadius({double notch = cardNotch}) => DS.br(BorderRadius.only(
        topLeft: const Radius.circular(CardRadius.corner),
        topRight: Radius.circular(notch),
        bottomLeft: const Radius.circular(CardRadius.corner),
        bottomRight: const Radius.circular(CardRadius.corner),
      ));

  static List<BoxShadow> get sectionShadow => ApprovedShadows.white;
  static List<BoxShadow> get cardIdle => FlowLook.cardIdle();
  static List<BoxShadow> cardSelected(ListingTone t) => FlowLook.cardSelected(t);
  static List<BoxShadow> fabGlow(ListingTone t) => DS.shadows([BoxShadow(color: t.g2.withValues(alpha: Alpha.v45), offset: const Offset(0, 10), blurRadius: 22)]);
}
