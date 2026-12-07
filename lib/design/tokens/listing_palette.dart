import 'package:flutter/material.dart';

import '../extra/kit_tone.dart';
import 'design_colors.dart';

class ListingPalette {
  const ListingPalette({
    required this.g1,
    required this.g2,
    required this.text,
    required this.page,
    required this.tint,
    required this.line,
    required this.shadow,
    required this.button,
  });

  final Color g1;
  final Color g2;
  final Color text;
  final Color page;
  final Color tint;
  final Color line;
  final Color shadow;
  final Color button;

  LinearGradient get gradient => LinearGradient(colors: [g1, g2], begin: Alignment.topLeft, end: Alignment.bottomRight);

  KitTone get tone => KitTone(accent: g1, accentDark: text, tint: tint, gradient: gradient, glow: g2);

  static const double haloAlpha = 0.16;
  static const double shadowAlpha = 0.55;

  Color get haloColor => shadow.withValues(alpha: haloAlpha);
  Color get glowShadow => shadow.withValues(alpha: shadowAlpha);

  static const ListingPalette indigo = ListingPalette(
    g1: DesignColors.brandNavy,
    g2: DesignColors.brandRoyal,
    text: DesignColors.brandNavy,
    page: DesignColors.brandPage,
    tint: DesignColors.brandTint,
    line: DesignColors.brandLine,
    shadow: DesignColors.brandRoyal,
    button: DesignColors.brandButton,
  );

  static const ListingPalette forest = ListingPalette(
    g1: Color(0xFF66BB6A),
    g2: Color(0xFF2E7D32),
    text: Color(0xFF17501B),
    page: Color(0xFFD8EEDA),
    tint: Color(0xFFEDF8EE),
    line: Color(0xFFBFE0C2),
    shadow: Color(0xFF2E7D32),
    button: Color(0xFFC4E2C6),
  );

  static const ListingPalette sunrise = ListingPalette(
    g1: Color(0xFFFFC371),
    g2: Color(0xFFFF8A3D),
    text: Color(0xFFB85A12),
    page: Color(0xFFFFF0DB),
    tint: Color(0xFFFFF6EA),
    line: Color(0xFFFFDDB0),
    shadow: Color(0xFFFF8A3D),
    button: Color(0xFFFFDDB8),
  );

  static const ListingPalette teal = ListingPalette(
    g1: Color(0xFF54D3C2),
    g2: Color(0xFF1FA396),
    text: Color(0xFF1FA396),
    page: Color(0xFFE0F5F2),
    tint: Color(0xFFEAF8F6),
    line: Color(0xFFBFE8E2),
    shadow: Color(0xFF1FA396),
    button: Color(0xFF1FA396),
  );

  static const ListingPalette coral = ListingPalette(
    g1: Color(0xFFFA7D82),
    g2: Color(0xFFE0525C),
    text: Color(0xFFB83A40),
    page: Color(0xFFFFE3DA),
    tint: Color(0xFFFFF1EC),
    line: Color(0xFFF8C8BB),
    shadow: Color(0xFFFA7D82),
    button: Color(0xFFF6CDC1),
  );
}

class MealsGradient {
  const MealsGradient({required this.g1, required this.g2, required this.shadow, required this.shadowAlpha, this.buttonColor});

  final Color g1;
  final Color g2;
  final Color shadow;
  final double shadowAlpha;
  final Color? buttonColor;

  LinearGradient get gradient => LinearGradient(colors: [g1, g2], begin: Alignment.topLeft, end: Alignment.bottomRight);
  Color get shadowColor => shadow.withValues(alpha: shadowAlpha);
  Color get button => buttonColor ?? g2;

  static const double haloAlpha = 0.16;

  static const MealsGradient cA = MealsGradient(g1: Color(0xFFFA7D82), g2: Color(0xFFFFB295), shadow: Color(0xFFFFB295), shadowAlpha: 0.6, buttonColor: Color(0xFFFA7D82));
  static const MealsGradient cB = MealsGradient(g1: DesignColors.brandNavy, g2: DesignColors.brandRoyal, shadow: DesignColors.brandRoyal, shadowAlpha: 0.6);
  static const MealsGradient cC = MealsGradient(g1: Color(0xFFFE95B6), g2: Color(0xFFFF5287), shadow: Color(0xFFFF5287), shadowAlpha: 0.6);
  static const MealsGradient cD = MealsGradient(g1: Color(0xFF6F72CA), g2: Color(0xFF1E1466), shadow: Color(0xFF1E1466), shadowAlpha: 0.6);
  static const MealsGradient cE = MealsGradient(g1: Color(0xFF66BB6A), g2: Color(0xFF2E7D32), shadow: Color(0xFF2E7D32), shadowAlpha: 0.55);
  static const MealsGradient cF = MealsGradient(g1: Color(0xFFFFC371), g2: Color(0xFFFF8A3D), shadow: Color(0xFFF57C00), shadowAlpha: 0.5, buttonColor: Color(0xFFF57C00));

  static const List<MealsGradient> all = [cA, cB, cC, cD, cE, cF];

  static MealsGradient at(int i) => all[i % all.length];
}

abstract final class ListingArt {
  static const String _dir = 'assets/images/design/travel3d/';

  static const String taxi = 'assets/images/design/hub/yellow_taxi.png';
  static const String motorcycle = 'assets/images/design/hub/motorcycle_3d.png';
  static const String bus = '${_dir}bus.png';
  static const String stay = '${_dir}camping.png';
  static const String hotel = stay;
  static const String hotelBuilding = '${_dir}hotel.png';
  static const String search = '${_dir}magnifying_glass_tilted_left.png';
  static const String profile = '${_dir}fox.png';
  static const String briefcase = '${_dir}briefcase.png';
  static const String flag = '${_dir}chequered_flag.png';
  static const String warning = '${_dir}warning.png';
  static const String bulb = '${_dir}light_bulb.png';
  static const String antenna = '${_dir}antenna_bars.png';
  static const String paw = '${_dir}paw_prints.png';
  static const String hotSprings = '${_dir}hot_springs.png';
  static const String potOfFood = '${_dir}pot_of_food.png';
  static const String bed = '${_dir}bed.png';
  static const String key = '${_dir}key.png';
  static const String luggage = '${_dir}luggage.png';
  static const String compass = '${_dir}compass.png';
  static const String backpack = '${_dir}backpack.png';
  static const String airplane = '${_dir}airplane.png';
  static const String mountain = '${_dir}mountain.png';
  static const String camping = '${_dir}camping.png';
  static const String fox = '${_dir}fox.png';
  static const String seedling = '${_dir}seedling.png';
  static const String cardIndex = '${_dir}card_index_dividers.png';
  static const String alarmClock = '${_dir}alarm_clock.png';
  static const String memo = '${_dir}memo.png';
  static const String shield = '${_dir}shield.png';
  static const String locked = '${_dir}locked.png';
  static const String mobilePhone = '${_dir}mobile_phone.png';
  static const String hinduTemple = '${_dir}hindu_temple.png';
  static const String sunriseMountains = '${_dir}sunrise_over_mountains.png';
  static const String canoe = '${_dir}canoe.png';
  static const String ferrisWheel = '${_dir}ferris_wheel.png';
  static const String classicalBuilding = '${_dir}classical_building.png';
  static const String tiger = '${_dir}tiger.png';
  static const String droplet = '${_dir}droplet.png';
  static const String rock = '${_dir}rock.png';
  static const String framedPicture = '${_dir}framed_picture.png';
  static const String houseWithGarden = '${_dir}house_with_garden.png';
  static const String lion = '${_dir}lion.png';
  static const String bridge = '${_dir}bridge_at_night.png';
  static const String castle = '${_dir}castle.png';
  static const String crown = '${_dir}crown.png';
  static const String diyaLamp = '${_dir}diya_lamp.png';
  static const String tree = '${_dir}deciduous_tree.png';
  static const String tulip = '${_dir}tulip.png';
  static const String tent = '${_dir}tent.png';
  static const String beach = '${_dir}beach_with_umbrella.png';
  static const String worldMap = '${_dir}world_map.png';
  static const String roundPushpin = '${_dir}round_pushpin.png';
  static const String panda = '${_dir}panda.png';
  static const String star = '${_dir}star.png';
  static const String moneyBag = '${_dir}money_bag.png';
  static const String speechBalloon = '${_dir}speech_balloon.png';
  static const String clipboard = '${_dir}clipboard.png';
  static const String pushpin = '${_dir}pushpin.png';
  static const String calendar = '${_dir}calendar.png';
  static const String loudspeaker = '${_dir}loudspeaker_3d.png';
  static const String camera = '${_dir}camera.png';
  static const String sunrise = '${_dir}sunrise.png';
  static const String bell = '${_dir}bell.png';
  static const String gear = '${_dir}gear.png';
  static const String friendRequest = '${_dir}friend_request.png';
  static const String chatRequest = '${_dir}chat_request.png';
  static const String profileViews = '${_dir}profile_views.png';
  static const String settingsGear = '${_dir}settings_gear.png';
  static const String friendsTabRequests = '${_dir}ft_requests.png';
  static const String friendsTabRequestsOn = '${_dir}ft_requests_on.png';
  static const String friendsTabFriends = '${_dir}ft_friends.png';
  static const String friendsTabFriendsOn = '${_dir}ft_friends_on.png';
  static const String friendsTabSent = '${_dir}ft_sent.png';
  static const String friendsTabSentOn = '${_dir}ft_sent_on.png';
  static const String friendsTabExplore = '${_dir}ft_explore.png';
  static const String friendsTabExploreOn = '${_dir}ft_explore_on.png';
  static const String trophyLevel0 = '${_dir}trophy_level_0.png';
  static const String trophyLevel1 = '${_dir}trophy_level_1.png';
  static const String trophyLevel2 = '${_dir}trophy_level_2.png';
  static const String trophyLevel3 = '${_dir}trophy_level_3.png';
  static const String trophyLevel4 = '${_dir}trophy_level_4.png';
  static const String trophyLevel5 = '${_dir}trophy_level_5.png';
  static const String trophyLevel6 = '${_dir}trophy_level_6.png';

  static String forVehicle(String? name) {
    final v = (name ?? '').toLowerCase();
    if (v.contains('bus') || v.contains('tempo') || v.contains('traveller') || v.contains('traveler')) return bus;
    return taxi;
  }
}
