import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_sheet.dart';

class DockInset extends InheritedWidget {
  const DockInset({super.key, required this.height, required super.child});

  final double height;

  // Latest dock height, for overlays (toasts) that live outside the body subtree.
  static double lastHeight = 0;

  static double of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<DockInset>()?.height ?? 0;

  @override
  bool updateShouldNotify(DockInset oldWidget) => oldWidget.height != height;
}

// Place as the Scaffold body: its MediaQuery.padding.bottom is the dock height there.
class DockInsetScope extends StatelessWidget {
  const DockInsetScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.paddingOf(context).bottom;
    DockInset.lastHeight = h;
    return DockInset(height: h, child: child);
  }
}

class SheetInsets {
  const SheetInsets._();

  static double dock(BuildContext context) => AppSheet.dockOf(context) ?? DockInset.of(context);

  // Inside the AppSheet host this is the dock for a panel that takes the keyboard itself (Sheet3D), else dock or keyboard.
  static double lift(BuildContext context) {
    final lifted = AppSheet.liftOf(context);
    if (lifted != null) return lifted;
    return math.max(DockInset.of(context), MediaQuery.viewInsetsOf(context).bottom);
  }
}

// Kept name: a sheet body on the dock or the keyboard is the AppSheet host (idempotent).
class DockLift extends StatelessWidget {
  const DockLift({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => AppSheetHost(child: child);
}

// Same as showModalBottomSheet, always on the nearest (tab) navigator and dock-aware, through the AppSheet host.
Future<T?> showDockSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  Color? backgroundColor,
  Color? barrierColor,
  double? elevation,
  Clip? clipBehavior,
  BoxConstraints? constraints,
  ShapeBorder? shape,
  bool isDismissible = true,
  bool enableDrag = true,
  bool useSafeArea = false,
}) =>
    AppSheet.show<T>(
      context,
      isScrollControlled: isScrollControlled,
      backgroundColor: backgroundColor,
      barrierColor: barrierColor,
      elevation: elevation,
      clipBehavior: clipBehavior,
      constraints: constraints,
      shape: shape,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      useSafeArea: useSafeArea,
      builder: builder,
    );
