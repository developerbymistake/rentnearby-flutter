import 'package:animations/animations.dart';
import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../config/app_tabs.dart';
import '../../../navigation/seeker_places.dart';
import '../../../navigation/tab_keys.dart';
import 'stay_map_screen.dart';

class StayNavigation {
  static const mapRouteName = '/stay-map';

  /// [inTab]: the map opens inside the Stays tab; false pushes it on the global navigator.
  static Future<void> openMap({bool? inTab}) async {
    final tab = inTab ?? !SeekerPlaces.hubActive;
    final nav = tab ? tabKeys[AppTabs.stays].currentState : Get.key.currentState;
    if (nav == null) return;
    if (tab) {
      AppSheet.dismissShellSheets();
      Route<dynamic>? top;
      nav.popUntil((route) {
        top = route;
        return route.settings.name == mapRouteName || route.isFirst;
      });
      if (top?.settings.name == mapRouteName) return;
    } else if (Get.currentRoute == mapRouteName) {
      return;
    }
    await nav.push(PageRouteBuilder<void>(
      settings: const RouteSettings(name: mapRouteName),
      transitionDuration: templateTransitionDuration,
      reverseTransitionDuration: templateTransitionDuration,
      pageBuilder: (_, _, _) => StayMapScreen(inTab: tab),
      transitionsBuilder: (_, animation, secondary, child) => SharedAxisTransition(
        fillColor: DesignColors.scaffold,
        animation: animation,
        secondaryAnimation: secondary,
        transitionType: SharedAxisTransitionType.horizontal,
        child: child,
      ),
    ));
  }
}
