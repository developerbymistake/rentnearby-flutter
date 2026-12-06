import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';

class SearchHeader extends StatelessWidget {
  const SearchHeader({super.key, required this.title, this.subtitle, this.trailing, this.inline = false});

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// The title sits beside the back button in one row (the destination page); false = under it.
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    final titleText = Semantics(
      header: true,
      child: Text(
        title,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: Ink3D.text(MediaQuery.sizeOf(context).width < 340 ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.18),
      ),
    );
    return KitStatusBar(
      lightIcons: false,
      child: Padding(
        padding: DS.insets(l: 18, t: 8, r: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (inline)
              Row(children: [const SearchBackButton(), Gap.h(12), Expanded(child: titleText), ?trailing])
            else ...[
              Row(children: [const SearchBackButton(), const Spacer(), ?trailing]),
              Gap.v(16),
              titleText,
            ],
            if (sub != null) ...[
              Gap.v(6),
              Text(sub, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.35, letterSpacing: 0)),
            ],
          ],
        ),
      ),
    );
  }
}

class SearchBackButton extends StatelessWidget {
  const SearchBackButton({super.key, this.tapKey = FlowHeader.backKey, this.onTap});

  final Key tapKey;

  /// Null = `maybePop`.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tip = MaterialLocalizations.of(context).backButtonTooltip;
    return Tooltip(
      message: tip,
      child: Tap3D(
        tapKey: tapKey,
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        label: tip,
        child: Container(
          width: HeaderButton3D.size,
          height: HeaderButton3D.size,
          decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
          child: Icon(Icons.chevron_left_rounded, size: HeaderButton3D.art, color: ListingTone.indigo.text),
        ),
      ),
    );
  }
}

class SearchMidSliver extends StatelessWidget {
  const SearchMidSliver({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, c) => SliverToBoxAdapter(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: math.max(0.0, c.remainingPaintExtent - DS.gv(70))),
            child: Center(child: Padding(padding: DS.gapInsets(l: 16, t: 12, r: 16), child: child)),
          ),
        ),
      );
}

class SearchEmptyCard extends StatelessWidget {
  const SearchEmptyCard(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: DS.sym(h: 20, v: 30),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: ApprovedShadows.white),
        child: Text(text, textAlign: TextAlign.center, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.sub, height: 1.5, letterSpacing: 0)),
      );
}

class SearchErrorCard extends StatelessWidget {
  static const double _actionFont = 14;

  const SearchErrorCard({super.key, required this.title, required this.actionLabel, required this.onAction});

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: DS.sym(h: 20, v: 26),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(24), boxShadow: ApprovedShadows.white),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Art3D(asset: ListingArt.worldMap, size: 96, shadowOffset: const Offset(3, 5), shadowBlur: 4)),
            Gap.v(10),
            Text(title, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, height: 1.45, letterSpacing: 0)),
            Gap.v(14),
            GradientPillButton(tone: ListingTone.indigo, label: actionLabel, onTap: onAction, height: 44, fontSize: _actionFont, expand: false),
          ],
        ),
      );
}
