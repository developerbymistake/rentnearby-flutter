import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

class _PagesChanged extends ChangeNotifier {
  void fire() => notifyListeners();
}

class TopRouteObserver extends NavigatorObserver {
  static final RxnString top = RxnString();
  static final List<Route<dynamic>> _pages = [];

  static final _PagesChanged _changed = _PagesChanged();

  /// Fires after every change of the page stack; sheets and dialogs are not pages.
  static Listenable get changes => _changed;

  static Route<dynamic>? get topPage => _pages.isEmpty ? null : _pages.last;

  static bool hasAny(Set<String> names) => _pages.any((r) => names.contains(r.settings.name));

  @visibleForTesting
  static void debugReset() {
    _pages.clear();
    top.value = null;
  }

  static void _set(Route<dynamic>? route) {
    if (route is PageRoute) top.value = route.settings.name;
  }

  // A page leaving may reveal a sheet or dialog: the top page is then the last one still on the stack.
  static Route<dynamic>? _revealed(Route<dynamic>? previous) =>
      previous is PageRoute || _pages.isEmpty ? previous : _pages.last;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) _pages.add(route);
    _set(route);
    _changed.fire();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) {
      _pages.remove(route);
      _set(_revealed(previousRoute));
      _changed.fire();
    }
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is! PageRoute) return;
    _pages.remove(route);
    if (route.settings.name == top.value) _set(_revealed(previousRoute));
    _changed.fire();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final i = oldRoute == null ? -1 : _pages.indexOf(oldRoute);
    if (newRoute is PageRoute) {
      if (i >= 0) {
        _pages[i] = newRoute;
      } else {
        _pages.add(newRoute);
      }
    } else if (i >= 0) {
      _pages.removeAt(i);
    }
    _set(newRoute);
    _changed.fire();
  }
}
