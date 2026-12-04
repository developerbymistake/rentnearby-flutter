import 'package:flutter/material.dart';

import '../design.dart';

/// Header of the account pages: back circle on its own row (with [trailing] at its right), big title and line under it.
class StackedPageHeader extends StatelessWidget {
  const StackedPageHeader({super.key, required this.title, this.subtitle, this.trailing, this.onBack});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    final size = PageHeader3D.buttonSize;
    final tip = MaterialLocalizations.of(context).backButtonTooltip;
    final sub = subtitle;
    final end = trailing;
    return Padding(
      padding: DS.insets(l: 18, t: 8, r: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Tap3D(
                key: FlowHeader.backKey,
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
                label: tip,
                exclude: true,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
                  child: Icon(Icons.chevron_left_rounded, size: HeaderButton3D.art, color: tone.text),
                ),
              ),
              Gap.h(10),
              Expanded(child: end == null ? const SizedBox.shrink() : Align(alignment: Alignment.centerRight, child: end)),
            ],
          ),
          Padding(
            padding: DS.gapInsets(t: 12),
            child: Semantics(
              header: true,
              child: Text(title, style: Ink3D.text(MediaQuery.sizeOf(context).width < 340 ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2)),
            ),
          ),
          if (sub != null)
            Padding(
              padding: DS.gapInsets(t: 4),
              child: Text(sub, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.35, letterSpacing: 0)),
            ),
        ],
      ),
    );
  }
}

/// Bare art, title, line and one inline button (empty and load-failed pages).
class PlainStateBlock extends StatelessWidget {
  const PlainStateBlock({super.key, required this.art, required this.title, this.message, this.actionLabel, this.onAction});

  final String art;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final label = actionLabel;
    return Padding(
      padding: DS.sym(h: 24, v: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Art3D(asset: art, size: 96, shadowBlur: 5, shadowOffset: const Offset(3, 6))),
          Gap.v(14),
          Text(title, textAlign: TextAlign.center, style: Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.4)),
          if (m != null && m.isNotEmpty)
            Padding(
              padding: DS.gapInsets(t: 6),
              child: Text(m, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.55, letterSpacing: 0)),
            ),
          if (label != null && onAction != null)
            Padding(
              padding: DS.gapInsets(t: 18),
              child: GradientPillButton(tone: ListingTone.indigo, label: label, onTap: onAction, height: 52, expand: false),
            ),
        ],
      ),
    );
  }
}

/// A label followed by the red required star; the label text itself stays unchanged.
class RequiredMark extends StatelessWidget {
  const RequiredMark({super.key, required this.child, required this.style, this.center = false});

  final Widget child;
  final TextStyle style;
  final bool center;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
        children: [
          Flexible(child: child),
          ExcludeSemantics(child: Text(' *', style: style.copyWith(color: Form3D.errorText))),
        ],
      );
}
