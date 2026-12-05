import 'dart:async';

import 'package:flutter/widgets.dart';

import '../config/app_routes.dart';
import '../features/explore/explore_route_names.dart';
import '../features/outings/outing_route_names.dart';
import 'system_settings_channel.dart';
import 'top_route_observer.dart';

/// The only owner of the screenshot block. A whole page is protected by one line in [protectedRoutes]; a tab or a
/// part of a page is wrapped in `SecureArea`.
class ScreenGuard with WidgetsBindingObserver {
  ScreenGuard({SystemSettingsChannel? channel}) : _channel = channel ?? SystemSettingsChannel.instance;

  static ScreenGuard instance = ScreenGuard();

  static const Set<String> protectedRoutes = {
    OutingRouteNames.friends,
    OutingRouteNames.friendRequests,
    OutingRouteNames.feed,
    OutingRouteNames.profileViews,
    AppRoutes.traveller,
    ExploreRouteNames.peopleNear,
  };

  final SystemSettingsChannel _channel;
  final Map<Object, Route<dynamic>> _areas = {};
  bool _on = false;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    TopRouteObserver.changes.addListener(_sync);
    WidgetsBinding.instance.addObserver(this);
    _sync();
  }

  void dispose() {
    if (!_started) return;
    _started = false;
    TopRouteObserver.changes.removeListener(_sync);
    WidgetsBinding.instance.removeObserver(this);
  }

  /// [route] is the route the area is built in; it counts only while that route is the top page.
  void hold(Object token, Route<dynamic> route) {
    _areas[token] = route;
    _sync();
  }

  void release(Object token) {
    if (_areas.remove(token) != null) _sync();
  }

  bool get wanted {
    final top = TopRouteObserver.topPage;
    if (top == null) return false;
    return protectedRoutes.contains(top.settings.name) || _areas.containsValue(top);
  }

  void _sync() {
    final next = wanted;
    if (next == _on) return;
    _on = next;
    _send();
  }

  void _send() => unawaited(_channel.setSecure(_on));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _on = wanted;
    _send();
  }
}
