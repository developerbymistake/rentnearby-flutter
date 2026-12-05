import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../outing_look.dart';

/// "Message group" (mock `.fab`): wide pill at the bottom centre, a round 58 button once the page scrolled
/// ([collapsed]) unless [collapsible] is false (the ended bar of X5 / C4b keeps its text); `muted` = the grey
/// `.fab.pend` look (offline copy, ended plan). Only this widget rebuilds on scroll.
class OutingFab extends StatelessWidget {
  const OutingFab({super.key, required this.collapsed, required this.label, required this.icon, required this.tone, required this.onTap, this.muted = false, this.collapsible = true});

  final ValueListenable<bool> collapsed;
  final bool collapsible;
  final String label;
  final IconData icon;
  final ListingTone tone;
  final VoidCallback onTap;
  final bool muted;

  static const Key fabKey = ValueKey('outing_fab');

  @override
  Widget build(BuildContext context) {
    final fg = muted ? Ink3D.copy : Colors.white;
    final fill = muted ? Form3D.fillOff : null;
    if (!collapsible) return _fab(false, fg, fill);
    return ValueListenableBuilder<bool>(valueListenable: collapsed, builder: (context, round, _) => _fab(round, fg, fill));
  }

  Widget _fab(bool round, Color fg, Color? fill) {
    final body = round
        ? Container(
            width: DS.s(OutingLook.fabRound),
            height: DS.s(OutingLook.fabRound),
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: muted ? null : tone.gradient, color: fill, boxShadow: muted ? null : OutingLook.fabGlow(tone)),
            child: Icon(icon, size: DS.s(24), color: fg),
          )
        : Container(
            constraints: BoxConstraints(minHeight: DS.s(OutingLook.fab)),
            padding: DS.sym(h: 26, v: 10),
            decoration: BoxDecoration(gradient: muted ? null : tone.gradient, color: fill, borderRadius: DS.circular(28), boxShadow: muted ? null : OutingLook.fabGlow(tone)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: DS.s(20), color: fg),
                Gap.h(10),
                Flexible(
                  child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, fg, letterSpacing: 0)),
                ),
              ],
            ),
          );
    return FabMorph(
      round: round,
      child: Semantics(
        key: fabKey,
        button: true,
        label: label,
        excludeSemantics: true,
        child: Tap3D(onTap: onTap, child: body),
      ),
    );
  }
}

/// Pill at the bottom centre <-> round button at the bottom right, sliding and resizing instead of jumping.
class FabMorph extends StatelessWidget {
  const FabMorph({super.key, required this.round, required this.child});

  final bool round;
  final Widget child;

  static const Duration duration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    final at = round ? Alignment.bottomRight : Alignment.bottomCenter;
    if (KitMotion.reduce(context)) return Align(alignment: at, heightFactor: 1, child: child);
    return AnimatedAlign(
      alignment: at,
      heightFactor: 1,
      duration: duration,
      curve: Curves.easeOut,
      child: AnimatedSize(duration: duration, curve: Curves.easeOut, alignment: at, clipBehavior: Clip.none, child: child),
    );
  }
}

class FabLift extends StatefulWidget {
  const FabLift({super.key, required this.lift, required this.glide, required this.bottom, required this.child});

  final ValueListenable<double> lift;
  final bool Function() glide;
  final double bottom;
  final Widget child;

  @override
  State<FabLift> createState() => _FabLiftState();
}

class _FabLiftState extends State<FabLift> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: FabMorph.duration, value: 1);
  late double _target = widget.lift.value;
  double _from = 0;

  double get _shown => _target + (_from - _target) * (1 - Curves.easeOut.transform(_anim.value));

  @override
  void initState() {
    super.initState();
    widget.lift.addListener(_move);
  }

  void _move() {
    final next = widget.lift.value;
    final now = _anim.isAnimating ? _shown : _target;
    if ((next - _target).abs() > DS.s(24) && widget.glide() && !KitMotion.reduce(context)) {
      _from = now;
      _target = next;
      _anim.forward(from: 0);
    } else {
      _target = next;
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.lift.removeListener(_move);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _anim,
        child: widget.child,
        builder: (context, child) => Positioned(
          left: DS.s(20),
          right: DS.s(20),
          bottom: widget.bottom + (_anim.isAnimating ? _shown : _target),
          child: child!,
        ),
      );
}
