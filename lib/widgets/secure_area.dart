import 'package:flutter/widgets.dart';

import '../services/screen_guard.dart';

/// Blocks screenshots while [active] and the page around it is on top. For a tab or part of a page; a whole page goes
/// in `ScreenGuard.protectedRoutes`. Works only on a page of the root
/// navigator: inside a sheet, a dialog or a bottom tab's own navigator it has no effect.
class SecureArea extends StatefulWidget {
  const SecureArea({super.key, this.active = true, required this.child});

  final bool active;
  final Widget child;

  @override
  State<SecureArea> createState() => _SecureAreaState();
}

class _SecureAreaState extends State<SecureArea> {
  final ScreenGuard _guard = ScreenGuard.instance;
  Route<dynamic>? _route;

  void _apply() {
    final route = _route;
    if (widget.active && route != null) {
      _guard.hold(this, route);
    } else {
      _guard.release(this);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    _apply();
  }

  @override
  void didUpdateWidget(SecureArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _apply();
  }

  @override
  void dispose() {
    _guard.release(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
