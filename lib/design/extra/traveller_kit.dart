import 'package:flutter/material.dart';

import '../../widgets/empty_section_line.dart';
import '../tokens/design_colors.dart';
import '../tokens/design_scale.dart';
import '../tokens/home_tokens.dart';
import 'art_3d.dart';
import 'ext_create_flow.dart';
import 'listing_chrome.dart';
import 'module_header.dart';
import 'pill_buttons_3d.dart';
import 'sheet_3d.dart';

class PlainHeader extends StatelessWidget {
  const PlainHeader({super.key, required this.title, this.subtitle, this.trailing, this.onBack, this.tone, this.safeTop = true});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  final ListingTone? tone;
  final bool safeTop;

  @override
  Widget build(BuildContext context) => KitStatusBar(
        lightIcons: false,
        child: SafeArea(
          top: safeTop,
          bottom: false,
          child: FlowHeader(tone: tone ?? ListingTone.indigo, title: title, subtitle: subtitle, trailing: trailing, onBack: onBack, large: true),
        ),
      );
}

class PlainCard extends StatelessWidget {
  const PlainCard({super.key, required this.child, this.onTap, this.semanticsLabel, this.padding, this.margin, this.border, this.clip = false});

  static const double radius = 24;

  final Widget child;
  final VoidCallback? onTap;
  final String? semanticsLabel;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? border;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final line = border;
    final card = Container(
      padding: padding ?? DS.all(14),
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(radius), boxShadow: ApprovedShadows.white),
      foregroundDecoration: line == null ? null : BoxDecoration(borderRadius: DS.circular(radius), border: Border.all(color: line, width: DS.s(2))),
      child: child,
    );
    return Padding(
      padding: margin ?? DS.gapInsets(l: 18, t: 12, r: 18),
      child: onTap == null ? card : Tap3D(onTap: onTap, label: semanticsLabel, child: card),
    );
  }
}

class PlainSection extends StatelessWidget {
  const PlainSection({super.key, required this.title, this.child, this.emptyLine, this.trailing, this.emptyKey})
      : assert(child != null || emptyLine != null);

  final String title;
  final Widget? child;
  final String? emptyLine;
  final Widget? trailing;
  final Key? emptyKey;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TitleRow3D(title: title, trailing: trailing),
          child ?? EmptySectionLine(emptyLine!, key: emptyKey),
        ],
      );
}

class PlainChipLine extends StatelessWidget {
  const PlainChipLine({super.key, required this.children, this.padding, this.controller});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: controller,
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        padding: padding ?? DS.gapInsets(l: 18, t: 12, r: 18),
        child: Row(
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) Gap.h(8), children[i]],
          ],
        ),
      );
}

class BigRadioDot extends StatelessWidget {
  const BigRadioDot({super.key, required this.selected, this.tone, this.compact = false, this.check = false});

  final bool selected;
  final ListingTone? tone;
  final bool compact;

  /// Selected = filled circle with a white tick instead of the thick ring.
  final bool check;

  @override
  Widget build(BuildContext context) {
    final size = DS.s(compact ? 22 : 28);
    if (check && selected) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: (tone ?? ListingTone.indigo).gradient),
        child: Icon(Icons.check_rounded, size: DS.s(compact ? 14 : 17), color: DesignColors.textInverse),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: DesignColors.surface,
        border: Border.all(color: selected ? (tone ?? ListingTone.indigo).g2 : DesignColors.textDisabled, width: DS.s(selected ? 7 : 2)),
      ),
    );
  }
}

class BigOptionRow extends StatelessWidget {
  const BigOptionRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.sub,
    this.leading,
    this.tag,
    this.trailing,
    this.radio = true,
    this.compact = false,
    this.tone,
    this.tapKey,
    this.check = false,
    this.outlined = false,
  });

  final bool check;

  /// White row with a light border when not selected (option lists on a white sheet).
  final bool outlined;
  final String title;
  final String? sub;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? tag;
  final Widget? trailing;
  final bool radio;
  final bool compact;
  final ListingTone? tone;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? ListingTone.indigo;
    final line = sub;
    final end = trailing ?? (radio ? BigRadioDot(selected: selected, tone: t, compact: compact, check: check) : null);
    final row = Container(
      constraints: BoxConstraints(minHeight: DS.s(compact ? 54 : 84)),
      padding: DS.sym(h: 18, v: compact ? 12 : 14),
      decoration: BoxDecoration(
        color: selected ? DesignColors.brandTint : (outlined ? DesignColors.surface : DesignColors.scaffold),
        borderRadius: DS.circular(compact ? 20 : 24),
        border: Border.all(color: selected ? t.g2 : (outlined ? DesignColors.brandButton : Colors.transparent), width: DS.s(2)),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, Gap.h(14)],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Ink3D.text(compact ? 15.5 : 18, FontWeight.w600, compact && selected ? t.text : Ink3D.title, height: 1.3, letterSpacing: 0)),
                if (line != null)
                  Padding(
                    padding: EdgeInsets.only(top: DS.s(4)),
                    child: Text(line, style: Ink3D.text(13.5, FontWeight.w400, Ink3D.grey, height: 1.4, letterSpacing: 0)),
                  ),
                if (tag != null) Padding(padding: EdgeInsets.only(top: DS.s(6)), child: tag),
              ],
            ),
          ),
          if (end != null) ...[Gap.h(14), end],
        ],
      ),
    );
    return Padding(
      padding: DS.gapInsets(b: 12),
      child: Tap3D(tapKey: tapKey, selected: selected, onTap: onTap, child: onTap == null ? Opacity(opacity: 0.45, child: row) : row),
    );
  }
}

class PinnedBar extends StatelessWidget {
  const PinnedBar({super.key, required this.children, this.dock = true});

  final List<Widget> children;

  /// False where the host already rides the keyboard (`BuddyPage.bottomBar`).
  final bool dock;

  @override
  Widget build(BuildContext context) {
    final bar = DecoratedBox(
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(26))),
        boxShadow: DS.shadows(Ink3D.topEdge),
      ),
      child: Padding(
        padding: DS.insets(l: 18, t: 14, r: 18, b: 14) + EdgeInsets.only(bottom: FlowKeyboard.safeBelow(context)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[if (i > 0) Gap.v(10), children[i]],
          ],
        ),
      ),
    );
    return dock ? KeyboardDock(safeArea: false, child: bar) : bar;
  }
}

/// Full width buttons (and a [SheetLinkButton]) one under another.
class StackedActions extends StatelessWidget {
  const StackedActions({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) Gap.v(10), children[i]],
        ],
      );
}

/// The quiet text action under the main button of a sheet or dialog.
class SheetLinkButton extends StatelessWidget {
  const SheetLinkButton({super.key, required this.label, required this.onTap, this.tone, this.muted = false});

  final String label;
  final VoidCallback? onTap;
  final ListingTone? tone;
  final bool muted;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: label,
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(48)),
          child: Center(
            heightFactor: 1,
            child: Padding(
              padding: DS.sym(h: 12, v: 6),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Ink3D.text(14, FontWeight.w700, onTap == null ? Ink3D.grey : (muted ? Ink3D.sub : (tone ?? ListingTone.indigo).text), letterSpacing: 0),
              ),
            ),
          ),
        ),
      );
}

/// Centred art, title and text: the body of a bottom sheet whose art sits inside the panel.
class ArtSheetBody extends StatelessWidget {
  const ArtSheetBody({super.key, required this.title, this.art, this.kicker, this.body, this.extra, this.artSize = 84});

  final String title;
  final String? art;
  final String? kicker;
  final String? body;
  final Widget? extra;
  final double artSize;

  @override
  Widget build(BuildContext context) {
    final image = art;
    final small = kicker;
    final text = body;
    final more = extra;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (image != null)
          Padding(
            padding: DS.gapInsets(b: 10),
            child: Center(child: ExcludeSemantics(child: Art3D(asset: image, size: artSize, shadowBlur: 5, shadowOffset: const Offset(3, 6)))),
          ),
        if (small != null) Text(small, textAlign: TextAlign.center, style: Ink3D.text(12.5, FontWeight.w600, Ink3D.grey, letterSpacing: 0.3)),
        Padding(
          padding: DS.sym(h: image == null ? 26 : 0),
          child: Semantics(header: true, namesRoute: true, child: Text(title, textAlign: TextAlign.center, style: Ink3D.text(22, FontWeight.w700, Ink3D.title, height: 1.25))),
        ),
        if (text != null)
          Padding(
            padding: DS.gapInsets(t: 8),
            child: Text(text, textAlign: TextAlign.center, style: Ink3D.text(14.5, FontWeight.w400, Ink3D.copy, height: 1.5)),
          ),
        if (more != null) Padding(padding: DS.gapInsets(t: 12), child: more),
      ],
    );
  }
}

/// Bottom sheet with a drag handle, [ArtSheetBody] and stacked buttons pinned under it. Open with `Sheet3D.show`.
class ArtSheet extends StatelessWidget {
  const ArtSheet({
    super.key,
    required this.title,
    this.tone,
    this.art,
    this.kicker,
    this.body,
    this.extra,
    this.actions = const [],
    this.footnote,
    this.showClose = true,
    this.grip = true,
    this.artSize = 84,
  });

  final String title;
  final ListingTone? tone;
  final String? art;
  final String? kicker;
  final String? body;
  final Widget? extra;
  final List<Widget> actions;
  final String? footnote;
  final bool showClose;
  final bool grip;
  final double artSize;

  @override
  Widget build(BuildContext context) => Sheet3D(
        tone: tone ?? ListingTone.indigo,
        grip: grip,
        showClose: showClose,
        footnote: footnote,
        footer: actions.isEmpty ? null : StackedActions(children: actions),
        child: ArtSheetBody(title: title, art: art, kicker: kicker, body: body, extra: extra, artSize: artSize),
      );
}
