import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../outing_look.dart';

/// White section card of the page (mock `.card3`: radius 24, padding 16 x 18, soft blue shadow).
class OutingSectionCard extends StatelessWidget {
  const OutingSectionCard({super.key, this.title, this.titleTrailing, this.action, required this.child, this.padding});

  final String? title;
  final Widget? titleTrailing;
  final Widget? action;
  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final t = title;
    return Container(
      margin: DS.gapInsets(b: 14),
      padding: padding ?? DS.sym(h: 18, v: 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(OutingLook.sectionRadius), boxShadow: OutingLook.sectionShadow),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (t != null) ...[
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Semantics(
                          header: true,
                          child: Text(t, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                        ),
                      ),
                      ?titleTrailing,
                    ],
                  ),
                ),
                if (action != null) ...[Gap.h(8), action!],
              ],
            ),
            Gap.v(8),
          ],
          child,
        ],
      ),
    );
  }
}

/// Small outlined pill of a section header or row (mock `.pill`; `filled` = `.pill.on`).
class OutingPill extends StatelessWidget {
  const OutingPill({super.key, required this.label, required this.onTap, this.tone, this.filled = false, this.icon, this.semanticsLabel});

  final String label;
  final VoidCallback? onTap;
  final ListingTone? tone;
  final bool filled;
  final IconData? icon;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? OutingLook.plan;
    final off = onTap == null;
    final ink = filled ? Colors.white : (off ? Ink3D.hint : t.text);
    final pill = Container(
      constraints: BoxConstraints(minHeight: DS.s(ControlSizes.smallPill)),
      padding: DS.sym(h: 16, v: 7),
      decoration: BoxDecoration(
        gradient: filled && !off ? t.gradient : null,
        color: filled && !off ? null : Colors.white,
        borderRadius: DS.circular(18),
        border: filled && !off ? null : Border.all(color: off ? Ink3D.line : t.g2, width: DS.s(1.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: DS.s(15), color: ink), Gap.h(4)],
          Text(label, maxLines: 1, style: Ink3D.text(13, FontWeight.w700, ink, letterSpacing: 0)),
        ],
      ),
    );
    return Semantics(
      button: true,
      enabled: !off,
      label: semanticsLabel ?? label,
      excludeSemantics: true,
      child: Tap3D(onTap: onTap, child: pill),
    );
  }
}

/// One coloured-icon row of the facts card (mock `.frow`): 38 icon tile, value text, optional chevron.
class OutingFactRow extends StatelessWidget {
  const OutingFactRow({super.key, required this.icon, required this.fill, required this.children, this.onTap, this.semanticsLabel});

  final IconData icon;
  final Color fill;
  final List<Widget> children;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: DS.sym(h: 12, v: 11),
      child: Row(
        children: [
          Container(
            width: DS.s(OutingLook.factIcon),
            height: DS.s(OutingLook.factIcon),
            decoration: BoxDecoration(color: fill, borderRadius: DS.circular(OutingLook.factIconRadius)),
            child: Icon(icon, size: DS.s(19), color: Ink3D.title),
          ),
          Gap.h(14),
          Expanded(child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: children)),
          if (onTap != null) ...[Gap.h(8), Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint)],
        ],
      ),
    );
    return Semantics(
      button: onTap != null,
      label: semanticsLabel,
      excludeSemantics: semanticsLabel != null,
      child: onTap == null ? row : Tap3D(onTap: onTap, child: row),
    );
  }

  static TextStyle get valueStyle => Ink3D.text(16, FontWeight.w600, Ink3D.title, letterSpacing: 0);
}
