import 'package:flutter/widgets.dart';
import '../config/app_map_state.dart';
import '../features/outings/outing_route_names.dart';

const _pauseRoutes = {
  '/phone-verify',
  '/basic-details',
  '/onboarding',
  '/chat-conversation',
  '/chats-list',
  '/listing-reports',
  '/report-detail',
  '/my-filed-reports',
  '/stay-setup',
  '/stay-basic-details',
  '/stay-rooms',
  '/stay-rules',
  '/stay-detail',
  '/stay-browse',
  '/my-stays',
  '/taxi-setup',
  '/taxi-vehicle',
  '/taxi-routes',
  '/my-taxi',
  '/taxi-detail',
  '/taxi-list',
  '/taxi-browse',
  '/trip-stay',
  '/map-lab',
  '/trip-taxi-request',
  '/trip-taxi-status',
  '/taxi-request-ring',
  '/taxi-requests',
  '/taxi-request-detail',
  '/taxi-bookings',
  '/taxi-rating',
  '/taxi-ready',
  OutingRouteNames.page,
  OutingRouteNames.myOutings,
  ...OutingRouteNames.pausesMaps,
};

class MapPauseObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pauseRoutes.contains(route.settings.name)) mapShouldPause.value = true;
    if (route.settings.name == '/stay-map') mapShouldPause.value = false;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // Only un-pause if the route now revealed ISN'T also a pause-route —
    // otherwise popping one paused screen back onto another (e.g.
    // /stay-rooms -> /stay-setup) incorrectly resumes the map while the
    // user is still on a screen that should keep it paused.
    if (_pauseRoutes.contains(route.settings.name) &&
        !_pauseRoutes.contains(previousRoute?.settings.name)) {
      mapShouldPause.value = false;
    }
    if (route.settings.name == '/stay-map' && _pauseRoutes.contains(previousRoute?.settings.name)) mapShouldPause.value = true;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_pauseRoutes.contains(route.settings.name) &&
        !_pauseRoutes.contains(previousRoute?.settings.name)) {
      mapShouldPause.value = false;
    }
  }
}
