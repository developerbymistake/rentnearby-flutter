import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

import '../../../../widgets/ring/ring_call_parts.dart';

/// Blue full screen of the taxi ring; back always closes through [onClose].
class DriverRingPage extends StatelessWidget {
  const DriverRingPage({super.key, required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  static final Color bottom = Color.lerp(DesignColors.primary, Colors.black, 0.35)!;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onClose();
      },
      child: Scaffold(
        backgroundColor: bottom,
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [DesignColors.brandRoyal, DesignColors.primary, bottom],
              stops: const [0, 0.55, 1],
            ),
          ),
          child: SizedBox.expand(child: SafeArea(child: child)),
        ),
      ),
    );
  }
}

/// Opening, failed and ended states of the taxi ring, with white buttons on blue.
class DriverRingState extends StatelessWidget {
  const DriverRingState({
    super.key,
    required this.eyebrow,
    this.art,
    this.spinner = false,
    required this.title,
    required this.sub,
    this.primary,
    this.onPrimary,
    this.secondary,
    this.onSecondary,
  });

  final String eyebrow;
  final String? art;
  final bool spinner;
  final String title;
  final String sub;
  final String? primary;
  final VoidCallback? onPrimary;
  final String? secondary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final a = art;
    final disc = DS.s(112);
    final p = primary;
    final s = secondary;
    return Padding(
      padding: DS.insets(l: 18, r: 18, t: 40, b: 48),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Text(eyebrow.toUpperCase(), textAlign: TextAlign.center, style: Ink3D.text(11, FontWeight.w500, Colors.white.withValues(alpha: Alpha.v80), letterSpacing: 0.6)),
                  Gap.v(36),
                  if (spinner)
                    SizedBox(
                      width: DS.s(88),
                      height: DS.s(88),
                      child: CircularProgressIndicator(
                        key: const ValueKey('ring_opening_spinner'),
                        strokeWidth: DS.s(4),
                        color: ListingPalette.sunrise.g1,
                        backgroundColor: Colors.white.withValues(alpha: Alpha.v18),
                      ),
                    )
                  else if (a != null)
                    Container(
                      width: disc,
                      height: disc,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: Alpha.v14)),
                      child: Art3D(asset: a, size: 72, shadowAlpha: Alpha.scrim),
                    ),
                  Gap.v(24),
                  Text(title, key: const ValueKey('ring_state_title'), textAlign: TextAlign.center, style: Ink3D.text(18, FontWeight.w700, Colors.white, height: 1.3)),
                  Gap.v(8),
                  Text(sub, key: const ValueKey('ring_state_sub'), textAlign: TextAlign.center, style: Ink3D.text(11.5, FontWeight.w500, Colors.white, height: 1.5)),
                ],
              ),
            ),
          ),
          if (p != null)
            WhitePillButton(key: const ValueKey('ring_state_primary'), tone: ListingTone.indigo, label: p, onTap: onPrimary, height: 44, fontSize: RingCallLook.pillFont),
          if (s != null) ...[
            Gap.v(10),
            _OutlineOnBlue(key: const ValueKey('ring_state_secondary'), label: s, onTap: onSecondary),
          ],
        ],
      ),
    );
  }
}

class _OutlineOnBlue extends StatelessWidget {
  const _OutlineOnBlue({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: label,
        exclude: true,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(48)),
          alignment: Alignment.center,
          padding: DS.sym(h: 14, v: 8),
          decoration: BoxDecoration(
            borderRadius: DS.circular(24),
            border: Border.all(color: Colors.white.withValues(alpha: Alpha.v80), width: DS.s(1.5)),
          ),
          child: Text(label, textAlign: TextAlign.center, style: Ink3D.text(RingCallLook.pillFont, FontWeight.w700, Colors.white, letterSpacing: 0)),
        ),
      );
}
