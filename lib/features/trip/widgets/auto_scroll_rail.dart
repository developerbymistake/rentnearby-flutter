import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../design/design.dart';

/// Endless self-moving rail; still for reduced motion, a screen reader or when all tiles fit.
class AutoScrollRail extends StatefulWidget {
  const AutoScrollRail({super.key, required this.itemCount, required this.itemWidth, required this.gap, required this.padding, required this.itemBuilder});

  final int itemCount;
  final double itemWidth;
  final double gap;
  final EdgeInsets padding;

  final IndexedWidgetBuilder itemBuilder;

  static const Duration perItem = Duration(seconds: 2);
  static const Duration resumeAfter = Duration(seconds: 2);

  @visibleForTesting
  static bool debugDisabled = false;

  static const Key loopKey = ValueKey('auto_rail_loop');
  static const Key stillKey = ValueKey('auto_rail_still');

  @override
  State<AutoScrollRail> createState() => _AutoScrollRailState();
}

class _AutoScrollRailState extends State<AutoScrollRail> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const int _lead = 1000;

  static const double _maxStep = 0.05;

  late final Ticker _ticker = createTicker(_tick);
  ScrollController? _scroll;
  Timer? _resume;
  Duration _last = Duration.zero;
  int _pointers = 0;
  bool _held = false;
  bool _loop = false;
  bool _covered = false;
  bool _muted = false;
  bool _background = false;

  double get _extent => widget.itemWidth + widget.gap;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _background = state != null && state != AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _covered = !(ModalRoute.isCurrentOf(context) ?? true);
    _muted = !TickerMode.valuesOf(context).enabled;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _background = state != AppLifecycleState.resumed;
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resume?.cancel();
    _ticker.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  void _sync() {
    final run = _loop && !_held && !_covered && !_muted && !_background;
    if (run == _ticker.isActive) return;
    if (run) {
      _last = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  void _tick(Duration elapsed) {
    final seconds = (elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond;
    _last = elapsed;
    final c = _scroll;
    if (c == null || !c.hasClients || seconds <= 0) return;
    final speed = _extent * Duration.microsecondsPerSecond / AutoScrollRail.perItem.inMicroseconds;
    c.jumpTo(c.offset + speed * (seconds > _maxStep ? _maxStep : seconds));
  }

  void _down(PointerDownEvent _) {
    _pointers++;
    _held = true;
    _resume?.cancel();
    _sync();
  }

  void _up(PointerEvent _) {
    if (_pointers > 0) _pointers--;
    _armResume();
  }

  // ScrollEnd is sent before isScrollingNotifier turns false, so the check runs in a microtask.
  bool _onScrollEnd(ScrollEndNotification _) {
    if (_held) {
      scheduleMicrotask(() {
        if (mounted) _armResume();
      });
    }
    return false;
  }

  void _armResume() {
    if (!_held || _pointers > 0) return;
    final c = _scroll;
    if (c != null && c.hasClients && c.position.isScrollingNotifier.value) return;
    _resume?.cancel();
    _resume = Timer(AutoScrollRail.resumeAfter, () {
      _held = false;
      _sync();
    });
  }

  @override
  Widget build(BuildContext context) {
    final still = AutoScrollRail.debugDisabled || KitMotion.reduce(context) || (MediaQuery.maybeAccessibleNavigationOf(context) ?? false);
    return LayoutBuilder(builder: (context, box) {
      final loop = !still && widget.itemCount * _extent > box.maxWidth;
      if (loop != _loop) {
        _loop = loop;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _sync();
        });
      }
      return loop ? _looping() : _still();
    });
  }

  Widget _still() => ListView.separated(
        key: AutoScrollRail.stillKey,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        clipBehavior: Clip.none,
        padding: widget.padding,
        itemCount: widget.itemCount,
        separatorBuilder: (_, _) => SizedBox(width: widget.gap),
        itemBuilder: (context, i) => SizedBox(width: widget.itemWidth, child: widget.itemBuilder(context, i)),
      );

  Widget _looping() {
    final c = _scroll ??= ScrollController(initialScrollOffset: _lead * widget.itemCount * _extent);
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: NotificationListener<ScrollEndNotification>(
        onNotification: _onScrollEnd,
        child: ListView.builder(
          key: AutoScrollRail.loopKey,
          controller: c,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          clipBehavior: Clip.none,
          padding: widget.padding,
          itemExtent: _extent,
          itemBuilder: (context, i) => Padding(
            padding: EdgeInsets.only(right: widget.gap),
            child: widget.itemBuilder(context, i % widget.itemCount),
          ),
        ),
      ),
    );
  }
}
