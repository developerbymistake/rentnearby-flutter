import 'package:flutter/material.dart';

import '../../../design/design.dart';

/// Pieces of the plain Stay Owner pages (mock own2b), shared by setup, enquiries and ring ready.
class StayPageBg extends StatelessWidget {
  const StayPageBg({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
        child: SizedBox.expand(child: child),
      );
}

/// Empty or failed page: art in a white disc, title, line and one button.
class StayPlainState extends StatelessWidget {
  const StayPlainState({super.key, required this.art, required this.title, this.message, this.actionLabel, this.onAction, this.topPad = 40});

  final String art;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final double topPad;

  @override
  Widget build(BuildContext context) {
    final msg = message;
    final label = actionLabel;
    return Padding(
      padding: DS.gapInsets(l: 24, t: topPad, r: 24, b: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Container(
              width: DS.s(168),
              height: DS.s(168),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: ApprovedShadows.white),
              child: Image.asset(art, width: DS.s(92), height: DS.s(92), fit: BoxFit.contain),
            ),
          ),
          Gap.v(20),
          Text(title, textAlign: TextAlign.center, style: Ink3D.text(21, FontWeight.w700, Ink3D.title, height: 1.3, letterSpacing: 0)),
          if (msg != null && msg.isNotEmpty)
            Padding(
              padding: DS.gapInsets(t: 6),
              child: Text(msg, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.45, letterSpacing: 0)),
            ),
          if (label != null)
            Padding(
              padding: DS.gapInsets(t: 22),
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: DS.s(240)),
                child: GradientPillButton(tone: ListingTone.indigo, label: label, onTap: onAction, expand: false),
              ),
            ),
        ],
      ),
    );
  }
}

/// White form card: small art, title, red star or "Optional", then the fields.
class StaySectionCard extends StatelessWidget {
  const StaySectionCard({super.key, required this.art, required this.title, required this.child, this.requiredMark = false, this.optional = false});

  final String art;
  final String title;
  final Widget child;
  final bool requiredMark;
  final bool optional;

  static const String optionalLabel = 'Optional';

  @override
  Widget build(BuildContext context) => PlainCard(
        padding: DS.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(child: Art3D(asset: art, size: 30)),
                Gap.h(10),
                Flexible(
                  child: Semantics(
                    header: true,
                    child: Text(title, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, height: 1.3, letterSpacing: 0)),
                  ),
                ),
                if (requiredMark) Text(' *', style: Ink3D.text(17, FontWeight.w700, Form3D.error, height: 1.3, letterSpacing: 0)),
                if (optional) ...[
                  Gap.h(8),
                  Text(optionalLabel, style: Ink3D.text(12, FontWeight.w600, Ink3D.grey, letterSpacing: 0)),
                ],
              ],
            ),
            Gap.v(12),
            child,
          ],
        ),
      );
}

/// Bar and label per step (Basic Details).
class StayStepBars extends StatelessWidget {
  const StayStepBars({super.key, required this.labels, required this.current});

  final List<String> labels;
  final int current;

  String _state(int i) => i < current ? 'done' : (i == current ? 'current' : 'to do');

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: 18, t: 10, r: 18),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[
              if (i > 0) Gap.h(8),
              Expanded(
                child: Semantics(
                  label: 'Step ${i + 1} of ${labels.length}, ${labels[i]}, ${_state(i)}',
                  excludeSemantics: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: DS.s(5),
                        decoration: BoxDecoration(color: i <= current ? DesignColors.brandRoyal : DesignColors.brandLine, borderRadius: DS.circular(3)),
                      ),
                      Gap.v(6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          labels[i],
                          maxLines: 1,
                          softWrap: false,
                          style: Ink3D.text(12, FontWeight.w700, i <= current ? DesignColors.brandNavy : Ink3D.grey, letterSpacing: 0),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      );
}

/// Light blue summary strip (listed price, the enquiry inside a dialog).
class StayTintStrip extends StatelessWidget {
  const StayTintStrip({super.key, required this.title, required this.value, this.subtitle, this.margin});

  final String title;
  final String? subtitle;
  final String value;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return Container(
      margin: margin,
      padding: DS.sym(h: 16, v: 12),
      decoration: BoxDecoration(color: DesignColors.brandTint, borderRadius: DS.circular(18)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w700, Ink3D.title, height: 1.3, letterSpacing: 0)),
                if (sub != null && sub.isNotEmpty) Text(sub, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w500, Ink3D.sub, height: 1.35, letterSpacing: 0)),
              ],
            ),
          ),
          if (value.isNotEmpty) ...[
            Gap.h(12),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: DS.s(130)),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(value, maxLines: 1, style: Ink3D.text(18, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0))),
            ),
          ],
        ],
      ),
    );
  }
}
