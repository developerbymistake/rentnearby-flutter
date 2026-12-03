import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../tokens/design_scale.dart';
import 'dock_inset.dart';

/// The ONE modal sheet host of the app. Every sheet entry point (Sheet3D.show, SheetFrame.show, showDockSheet and the
/// feature wrappers built on them) opens through [AppSheet.show]. Sheets sit on the root navigator, above the tab bar.
abstract final class AppSheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool isScrollControlled = true,
    bool isDismissible = true,
    bool enableDrag = true,
    bool useSafeArea = false,
    bool useRootNavigator = true,
    Color? backgroundColor,
    Color? barrierColor,
    double? elevation,
    Clip? clipBehavior,
    BoxConstraints? constraints,
    ShapeBorder? shape,
  }) {
    final fromShell = useRootNavigator && _opensFromShell(context);
    return showModalBottomSheet<T>(
        context: context,
        isScrollControlled: isScrollControlled,
        useRootNavigator: useRootNavigator,
        isDismissible: isDismissible,
        enableDrag: enableDrag,
        useSafeArea: useSafeArea,
        backgroundColor: backgroundColor,
        barrierColor: barrierColor,
        elevation: elevation,
        clipBehavior: clipBehavior,
        constraints: constraints,
        shape: shape,
        builder: (c) {
          final host = AppSheetHost(child: builder(c));
          return fromShell ? _ShellSheetMark(child: host) : host;
        },
      );
  }

  // Sheets opened from inside a tab. They cover the whole shell, so a tab switch, shell change, logout or tab-local
  // map push has to close them itself ([dismissShellSheets]); sheets opened from pushed pages are not in this set.
  static final Set<ModalRoute<Object?>> _shellSheets = {};

  static bool get hasShellSheet => _shellSheets.any((r) => r.isActive);

  static void dismissShellSheets() {
    final open = _shellSheets.toList().reversed;
    _shellSheets.clear();
    for (final route in open) {
      final nav = route.navigator;
      if (nav == null || !route.isActive) continue;
      if (route.isCurrent) {
        nav.pop();
      } else {
        nav.removeRoute(route);
      }
    }
  }

  static bool _opensFromShell(BuildContext context) {
    final root = Navigator.of(context, rootNavigator: true);
    if (Navigator.of(context) != root) return true;
    Route<dynamic>? top;
    root.popUntil((route) {
      top = route;
      return true;
    });
    return _shellSheets.contains(top);
  }

  /// Free room kept above a sheet (art included) under the status area.
  static double get topGap => DS.s(60);

  /// Share of the window height a soft keyboard is expected to take; sheets choose their layout once at open with it.
  static const double keyboardShare = 0.42;

  /// Room for the whole sheet (art included) with the keyboard closed. Never changes while the keyboard moves.
  static double closedRoom(BuildContext context) =>
      MediaQuery.sizeOf(context).height - MediaQuery.viewPaddingOf(context).top - topGap - SheetInsets.dock(context);

  static double expectedKeyboard(BuildContext context) => MediaQuery.sizeOf(context).height * keyboardShare;

  static _AppSheetScope? _scope(BuildContext context, _Aspect aspect) =>
      InheritedModel.inheritFrom<_AppSheetScope>(context, aspect: aspect);

  static bool inHost(BuildContext context) => context.getInheritedWidgetOfExactType<_AppSheetScope>() != null;

  /// True while a soft keyboard covers the sheet. Rebuilds the caller only when it opens or closes.
  static bool keyboardOpen(BuildContext context) {
    final s = _scope(context, _Aspect.open);
    if (s != null) return s.keyboard > 0;
    return MediaQuery.viewInsetsOf(context).bottom > DockInset.of(context);
  }

  /// The part of the keyboard the sheet takes inside its panel (the sheet itself rises as far as its room allows).
  static double restOf(BuildContext context) => _scope(context, _Aspect.rest)?.rest ?? 0;

  static bool _holding(BuildContext context) => (_scope(context, _Aspect.holding)?.rest ?? 0) > 0;

  static double? dockOf(BuildContext context) => _scope(context, _Aspect.dock)?.dock;

  static double? liftOf(BuildContext context) => _scope(context, _Aspect.lift)?.lift;

  /// Focuses [node] once the enclosing route has finished its entrance, so the keyboard never opens during the slide.
  /// Returns a canceller for dispose.
  static VoidCallback focusWhenOpen(BuildContext context, FocusNode node) {
    final animation = ModalRoute.of(context)?.animation;
    var live = true;
    void focus() {
      if (live && node.context != null && node.canRequestFocus && !node.hasFocus) node.requestFocus();
    }

    if (animation == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => focus());
      return () => live = false;
    }
    AnimationStatusListener? onStatus;
    void stopListening() {
      final l = onStatus;
      if (l != null) animation.removeStatusListener(l);
      onStatus = null;
    }

    void listen() {
      if (!live || onStatus != null) return;
      if (animation.status == AnimationStatus.completed) {
        focus();
        return;
      }
      onStatus = (status) {
        if (status == AnimationStatus.completed) {
          stopListening();
          focus();
        } else if (status == AnimationStatus.dismissed) {
          stopListening();
        }
      };
      animation.addStatusListener(onStatus!);
    }

    if (animation.status == AnimationStatus.completed) {
      // A pushed page is offstage for its first frame (HeroController measuring) and its animation then reads complete.
      WidgetsBinding.instance.addPostFrameCallback((_) => listen());
    } else {
      listen();
    }
    return () {
      live = false;
      stopListening();
    };
  }
}

class _ShellSheetMark extends StatefulWidget {
  const _ShellSheetMark({required this.child});

  final Widget child;

  @override
  State<_ShellSheetMark> createState() => _ShellSheetMarkState();
}

class _ShellSheetMarkState extends State<_ShellSheetMark> {
  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_route != null) return;
    _route = ModalRoute.of(context);
    if (_route != null) AppSheet._shellSheets.add(_route!);
  }

  @override
  void dispose() {
    AppSheet._shellSheets.remove(_route);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

enum _Aspect { rest, holding, open, dock, lift }

class _AppSheetScope extends InheritedModel<_Aspect> {
  const _AppSheetScope({required this.host, required this.dock, required this.keyboard, required this.rest, required this.frozen, required super.child});

  final _AppSheetHostState host;
  final double dock;
  final double keyboard;
  final double rest;
  final bool frozen;

  // Legacy SheetInsets.lift: the dock, plus the keyboard only for content that does not take it inside a panel.
  double get lift => dock + (frozen ? 0 : keyboard);

  @override
  bool updateShouldNotify(_AppSheetScope old) =>
      old.dock != dock || old.keyboard != keyboard || old.rest != rest || old.frozen != frozen;

  @override
  bool updateShouldNotifyDependent(_AppSheetScope old, Set<_Aspect> aspects) =>
      (aspects.contains(_Aspect.rest) && old.rest != rest) ||
      (aspects.contains(_Aspect.holding) && (old.rest > 0) != (rest > 0)) ||
      (aspects.contains(_Aspect.open) && (old.keyboard > 0) != (keyboard > 0)) ||
      (aspects.contains(_Aspect.dock) && old.dock != dock) ||
      (aspects.contains(_Aspect.lift) && old.lift != lift);
}

/// Hosts one sheet: the sheet sits on the dock with the keyboard closed and on the keyboard when it opens.
/// The panel is laid out once from the keyboard-closed room; the keyboard only lifts the sheet (the panel keeps its
/// constraints, so nothing inside is laid out again) as far as the room above allows, and the rest of the keyboard is
/// taken by [AppSheetSpacer] inside the panel. Descendants see no keyboard inset, so nothing below rebuilds on it.
/// Content without an [AppSheetSpacer] keeps the plain lift: its max height is reduced by the keyboard.
class AppSheetHost extends StatefulWidget {
  const AppSheetHost({super.key, required this.child});

  final Widget child;

  @override
  State<AppSheetHost> createState() => _AppSheetHostState();
}

class _AppSheetHostState extends State<AppSheetHost> {
  int _spacers = 0;
  double? _childHeight;
  double? _maxHeight;
  double _keyboard = 0;
  double _dock = 0;
  double _topGap = 0;
  double _builtRest = 0;
  bool _fixScheduled = false;

  bool get _frozen => _spacers > 0;

  double _restFor(double? childHeight, double? maxHeight) {
    if (!_frozen || _keyboard <= 0 || childHeight == null || maxHeight == null) return 0;
    final room = math.max(0.0, maxHeight - _topGap - _dock - childHeight);
    return math.max(0.0, _keyboard - room);
  }

  void _scheduleFix() {
    if (_fixScheduled) return;
    _fixScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fixScheduled = false;
      if (mounted) setState(() {});
    });
  }

  void _addSpacer() {
    _spacers++;
    if (_spacers == 1 && _keyboard > 0) _scheduleFix();
  }

  void _removeSpacer() {
    _spacers--;
    if (_spacers == 0 && _keyboard > 0) _scheduleFix();
  }

  void _onLayout(double childHeight, double maxHeight) {
    _childHeight = childHeight;
    _maxHeight = maxHeight;
    if ((_restFor(childHeight, maxHeight) - _builtRest).abs() > 0.5) _scheduleFix();
  }

  @override
  Widget build(BuildContext context) {
    final outer = context.getInheritedWidgetOfExactType<_AppSheetScope>();
    if (outer != null && !identical(outer.host, this)) return widget.child;
    _dock = DockInset.of(context);
    _keyboard = math.max(0.0, MediaQuery.viewInsetsOf(context).bottom - _dock);
    _topGap = MediaQuery.viewPaddingOf(context).top + AppSheet.topGap;
    final rest = _restFor(_childHeight, _maxHeight);
    _builtRest = rest;
    return _AppSheetScope(
      host: this,
      dock: _dock,
      keyboard: _keyboard,
      rest: rest,
      frozen: _frozen,
      child: _KeyboardLift(
        dock: _dock,
        keyboard: _keyboard,
        topGap: _topGap,
        frozen: _frozen,
        onLayout: _onLayout,
        child: _HostMedia(dock: _dock, child: widget.child),
      ),
    );
  }
}

// Descendants get the dock taken out of the bottom padding and no keyboard inset; the data stays equal while the
// keyboard moves, so no descendant is notified.
class _HostMedia extends StatelessWidget {
  const _HostMedia({required this.dock, required this.child});

  final double dock;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        padding: mq.padding.copyWith(bottom: math.max(0.0, mq.padding.bottom - dock)),
        viewPadding: mq.viewPadding.copyWith(bottom: math.max(0.0, mq.viewPadding.bottom - dock)),
        viewInsets: mq.viewInsets.copyWith(bottom: 0),
      ),
      child: child,
    );
  }
}

class _KeyboardLift extends SingleChildRenderObjectWidget {
  const _KeyboardLift({required this.dock, required this.keyboard, required this.topGap, required this.frozen, required this.onLayout, super.child});

  final double dock;
  final double keyboard;
  final double topGap;
  final bool frozen;
  final void Function(double childHeight, double maxHeight) onLayout;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderKeyboardLift(dock, keyboard, topGap, frozen, onLayout);

  @override
  void updateRenderObject(BuildContext context, _RenderKeyboardLift renderObject) {
    renderObject
      ..dock = dock
      ..keyboard = keyboard
      ..topGap = topGap
      ..frozen = frozen
      ..onLayout = onLayout;
  }
}

// The sheet bottom sits on dock + lift. In frozen mode the child keeps the same constraints whatever the keyboard
// does (its layout is reused), only this box grows, so the route moves the sheet up without laying out the panel.
// Growing the box (not a paint transform) keeps hit testing right for the lifted part.
class _RenderKeyboardLift extends RenderShiftedBox {
  _RenderKeyboardLift(this._dock, this._keyboard, this._topGap, this._frozen, this.onLayout) : super(null);

  void Function(double childHeight, double maxHeight) onLayout;

  double _dock;
  set dock(double v) {
    if (v == _dock) return;
    _dock = v;
    markNeedsLayout();
  }

  double _keyboard;
  set keyboard(double v) {
    if (v == _keyboard) return;
    _keyboard = v;
    markNeedsLayout();
  }

  double _topGap;
  set topGap(double v) {
    if (v == _topGap) return;
    _topGap = v;
    markNeedsLayout();
  }

  bool _frozen;
  set frozen(bool v) {
    if (v == _frozen) return;
    _frozen = v;
    markNeedsLayout();
  }

  BoxConstraints _inner(BoxConstraints c) {
    final below = _dock + (_frozen ? 0 : _keyboard);
    final max = c.hasBoundedHeight ? math.max(0.0, c.maxHeight - below) : double.infinity;
    return BoxConstraints(minWidth: c.minWidth, maxWidth: c.maxWidth, maxHeight: max);
  }

  double _liftFor(BoxConstraints c, double childHeight) {
    if (!_frozen || !c.hasBoundedHeight) return _keyboard;
    return math.min(_keyboard, math.max(0.0, c.maxHeight - _topGap - _dock - childHeight));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final c = child;
    if (c == null) return constraints.constrain(Size(0, _dock + _keyboard));
    final s = c.getDryLayout(_inner(constraints));
    return constraints.constrain(Size(s.width, s.height + _dock + _liftFor(constraints, s.height)));
  }

  @override
  double computeMinIntrinsicHeight(double width) => (child?.getMinIntrinsicHeight(width) ?? 0) + _dock;

  @override
  double computeMaxIntrinsicHeight(double width) => (child?.getMaxIntrinsicHeight(width) ?? 0) + _dock;

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.constrain(Size(0, _dock + _keyboard));
      return;
    }
    c.layout(_inner(constraints), parentUsesSize: true);
    (c.parentData! as BoxParentData).offset = Offset.zero;
    final h = c.size.height;
    size = constraints.constrain(Size(c.size.width, h + _dock + _liftFor(constraints, h)));
    if (constraints.hasBoundedHeight) onLayout(h, constraints.maxHeight);
  }
}

/// Takes the part of the keyboard the sheet cannot rise for, at the end of a fixed-height panel, so the footer above
/// it stays on the keyboard. Only this box rebuilds while the keyboard moves.
class AppSheetSpacer extends StatefulWidget {
  const AppSheetSpacer({super.key, this.absorb = 0});

  /// Empty padding already below the content, which the keyboard may cover.
  final double absorb;

  @override
  State<AppSheetSpacer> createState() => _AppSheetSpacerState();
}

class _AppSheetSpacerState extends State<AppSheetSpacer> {
  _AppSheetHostState? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = context.getInheritedWidgetOfExactType<_AppSheetScope>()?.host;
    if (identical(host, _host)) return;
    _host?._removeSpacer();
    _host = host;
    host?._addSpacer();
  }

  @override
  void dispose() {
    _host?._removeSpacer();
    _host = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(height: math.max(0.0, AppSheet.restOf(context) - widget.absorb));
}

/// Keeps a content-sized (hug) panel at its keyboard-closed height while [AppSheetSpacer] takes part of the keyboard,
/// so the panel does not grow or jump; its body scrolls instead.
class AppSheetHold extends StatelessWidget {
  const AppSheetHold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => _PanelHold(hold: AppSheet._holding(context), child: child);
}

class _PanelHold extends SingleChildRenderObjectWidget {
  const _PanelHold({required this.hold, super.child});

  final bool hold;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPanelHold(hold);

  @override
  void updateRenderObject(BuildContext context, _RenderPanelHold renderObject) => renderObject.hold = hold;
}

class _RenderPanelHold extends RenderProxyBox {
  _RenderPanelHold(this._hold);

  double? _closed;

  bool _hold;
  set hold(bool v) {
    if (v == _hold) return;
    _hold = v;
    markNeedsLayout();
  }

  BoxConstraints _childConstraints(BoxConstraints c) {
    final closed = _closed;
    if (!_hold || closed == null) return c;
    return c.tighten(height: c.constrainHeight(closed));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => child?.getDryLayout(_childConstraints(constraints)) ?? constraints.smallest;

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    final held = _hold && _closed != null;
    c.layout(_childConstraints(constraints), parentUsesSize: true);
    if (!held) _closed = c.size.height;
    size = constraints.constrain(c.size);
  }
}

/// Wraps a text field so its autofocus waits until the route has finished sliding in.
class DeferredAutofocus extends StatefulWidget {
  const DeferredAutofocus({super.key, required this.autofocus, this.focusNode, required this.builder});

  final bool autofocus;
  final FocusNode? focusNode;
  final Widget Function(BuildContext context, FocusNode? focusNode) builder;

  @override
  State<DeferredAutofocus> createState() => _DeferredAutofocusState();
}

class _DeferredAutofocusState extends State<DeferredAutofocus> {
  FocusNode? _own;
  VoidCallback? _cancel;

  FocusNode? get _node => widget.focusNode ?? (widget.autofocus ? (_own ??= FocusNode()) : null);

  void _arm() {
    if (!widget.autofocus || _cancel != null) return;
    _cancel = AppSheet.focusWhenOpen(context, _node!);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _arm();
  }

  @override
  void didUpdateWidget(DeferredAutofocus old) {
    super.didUpdateWidget(old);
    if (!old.autofocus && widget.autofocus) _arm();
  }

  @override
  void dispose() {
    _cancel?.call();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _node);
}
