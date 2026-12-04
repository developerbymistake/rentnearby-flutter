import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/extra/ext_chat.dart';
import '../../../widgets/empty_section_line.dart';
import '../../../widgets/tab_header.dart';
import '../../social/a/profile/profile_look.dart';
import '../../trip/widgets/hub/hub_tokens.dart';

abstract final class OwnerUi {
  static const ListingPalette palette = ListingPalette.indigo;
  static ListingTone get tone => ListingTone.indigo;
  static const Color accent = DesignColors.primary;
  static const Color refresh = DesignColors.brandRoyal;
  static const Color dangerText = Color(0xFFB83A40);
  static const Color dangerLine = Color(0xFFF0B7BB);

  /// Must equal the top colour of [HubTokens.pageGradient] (no seam under the header).
  static const Color headerFill = DesignColors.brandTint;

  static BorderRadius get radius => DS.circular(24);
  static List<BoxShadow> get shadow => ApprovedShadows.white;

  static EdgeInsets get cardMargin => DS.insets(l: 18, t: 14, r: 18);

  static double textWidth(BuildContext context, String text, TextStyle style) {
    final p = TextPainter(text: TextSpan(text: text, style: style), maxLines: 1, textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))..layout();
    final w = p.width;
    p.dispose();
    return w;
  }

  static bool rowStacks(BuildContext context, {required double maxWidth, required String title, required String button}) {
    final pill = textWidth(context, button, Ink3D.text(12.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)) + DS.s(14) * 2 + DS.s(3);
    final pillWidth = pill < DS.s(48) ? DS.s(48) : pill;
    final used = DS.s(14) * 2 + DS.s(56) + DS.gh(14) + DS.gh(8) + pillWidth;
    return textWidth(context, title, Ink3D.text(15, FontWeight.w500, Ink3D.title, height: 1.3, letterSpacing: 0)) > maxWidth - used;
  }
}

class OwnerBlueFrame extends StatelessWidget {
  const OwnerBlueFrame({super.key, required this.title, required this.child, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) => BlueTabFrame(title: title, subtitle: subtitle, child: child);
}

class OwnerPlainFrame extends StatelessWidget {
  const OwnerPlainFrame({super.key, required this.title, required this.child, this.subtitle, this.onBack, this.showIcons = true, this.trailing, this.keepTrailing = false});

  /// A small art [trailing] stays beside the title on narrow screens and the subtitle wraps.
  final bool keepTrailing;

  static const Key backKey = ValueKey('owner_header_back');

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget child;

  /// Bell and chats beside a back header; the tab roots (no back) always have them.
  final bool showIcons;

  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final page = DecoratedBox(
      decoration: const BoxDecoration(gradient: HubTokens.pageGradient),
      child: Material(type: MaterialType.transparency, child: child),
    );
    final back = onBack;
    if (back == null) {
      return TabHeaderFrame(title: title, subtitle: subtitle, color: OwnerUi.headerFill, child: page);
    }
    return KitStatusBar(
      lightIcons: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: _BackHeader(title: title, subtitle: subtitle, onBack: back, showIcons: showIcons, trailing: trailing, keepTrailing: keepTrailing),
          ),
          Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: page)),
        ],
      ),
    );
  }
}

class _BackHeader extends StatelessWidget {
  const _BackHeader({required this.title, required this.subtitle, required this.onBack, required this.showIcons, this.trailing, this.keepTrailing = false});

  final bool keepTrailing;

  final String title;
  final String? subtitle;
  final VoidCallback onBack;
  final bool showIcons;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final line = subtitle;
    final end = trailing;
    final drop = end != null && !keepTrailing && (MediaQuery.sizeOf(context).width < 360 || MediaQuery.textScalerOf(context).scale(10) > 11.5);
    return ColoredBox(
      color: OwnerUi.headerFill,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: DS.insets(l: 18, t: 10, r: 18, b: 14, scaled: false),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
          Row(
            children: [
              ChatRoundButton3D(
                  key: OwnerPlainFrame.backKey, icon: Icons.chevron_left_rounded, onTap: onBack, tooltip: 'Back', tone: ListingTone.indigo, size: HeaderButton3D.size, scaled: false),
              SizedBox(width: DS.s(12, scaled: false)),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(title, maxLines: 1, style: Ink3D.text(28, FontWeight.w700, Ink3D.title, height: 1.25, scaled: false)),
                      ),
                    ),
                    if (line != null) Text(line, maxLines: keepTrailing ? 3 : 1, overflow: TextOverflow.ellipsis, style: TabHeader.subtitleStyle),
                  ],
                ),
              ),
              if (end != null && !drop) ...[SizedBox(width: DS.s(10, scaled: false)), end],
              if (showIcons) ...[
                SizedBox(width: DS.s(10, scaled: false)),
                const TabHeaderIcons(),
              ],
            ],
          ),
          if (drop) end,
          ]),
        ),
      ),
    );
  }
}

class OwnerCard extends StatelessWidget {
  const OwnerCard({super.key, required this.child, this.padding, this.margin, this.onTap, this.color = DesignColors.surface});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final radius = OwnerUi.radius;
    final body = Padding(padding: padding ?? DS.all(16), child: child);
    return Padding(
      padding: margin ?? OwnerUi.cardMargin,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: radius, boxShadow: OwnerUi.shadow),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: onTap == null ? body : InkWell(onTap: onTap, child: body),
        ),
      ),
    );
  }
}

class OwnerEmptyLine extends StatelessWidget {
  const OwnerEmptyLine({super.key, required this.text, required this.art, this.margin});

  final String text;
  final String art;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => OwnerCard(
        margin: margin,
        child: Row(
          children: [
            ExcludeSemantics(child: Art3D(asset: art, size: 40, shadowBlur: 4, shadowOffset: const Offset(3, 4))),
            Gap.h(12),
            Expanded(child: Text(text, style: EmptySectionLine.style)),
          ],
        ),
      );
}

class OwnerSectionTitle extends StatelessWidget {
  const OwnerSectionTitle({super.key, required this.title, this.meter, this.link, this.onLink, this.trailing, this.margin});

  final String title;
  final String? meter;
  final String? link;
  final VoidCallback? onLink;
  final Widget? trailing;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final label = link;
    final meta = meter;
    final end = trailing;
    return Padding(
      padding: margin ?? DS.insets(l: 18, t: 22, r: 18),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Wrap(
                spacing: DS.gh(10),
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(title, style: Ink3D.text(19, FontWeight.w600, Ink3D.body, letterSpacing: 0)),
                  if (meta != null) Text(meta, style: Ink3D.text(13, FontWeight.w400, Ink3D.copy, letterSpacing: 0)),
                ],
              ),
            ),
          ),
          if (label != null) ...[
            Gap.h(8),
            TextButton(
              onPressed: onLink,
              style: TextButton.styleFrom(padding: DS.sym(h: 4), minimumSize: Size(DS.s(48), DS.s(40))),
              child: Text(label, maxLines: 1, style: Ink3D.text(13, FontWeight.w600, DesignColors.primary, letterSpacing: 0)),
            ),
          ],
          if (end != null) ...[Gap.h(8), end],
        ],
      ),
    );
  }
}

class OwnerQuickAction {
  const OwnerQuickAction({required this.tone, required this.art, required this.title, required this.sub, required this.onTap, this.key});

  final ListingTone tone;
  final String art;
  final String title;
  final String sub;
  final VoidCallback? onTap;
  final Key? key;
}

class OwnerQuickGrid extends StatelessWidget {
  const OwnerQuickGrid({super.key, required this.actions, this.margin});

  final List<OwnerQuickAction> actions;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    final gap = DS.s(10);
    final rows = <Widget>[];
    for (var i = 0; i < actions.length; i += 2) {
      if (i > 0) rows.add(SizedBox(height: gap));
      if (i + 1 == actions.length) {
        rows.add(_QuickTile(key: actions[i].key, action: actions[i], wide: true));
      } else {
        rows.add(IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _QuickTile(key: actions[i].key, action: actions[i])),
              SizedBox(width: gap),
              Expanded(child: _QuickTile(key: actions[i + 1].key, action: actions[i + 1])),
            ],
          ),
        ));
      }
    }
    return Padding(
      padding: margin ?? OwnerUi.cardMargin,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({super.key, required this.action, this.wide = false});

  final OwnerQuickAction action;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final art = ExcludeSemantics(child: Art3D(asset: action.art, size: 46, shadowBlur: 4, shadowOffset: const Offset(3, 4)));
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(action.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Colors.white, height: 1.25, letterSpacing: 0)),
        Text(action.sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w500, Colors.white, height: 1.35, letterSpacing: 0)),
      ],
    );
    return Tap3D(
      onTap: action.onTap,
      label: action.title,
      exclude: true,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: action.tone.gradient, borderRadius: OwnerUi.radius, boxShadow: ApprovedShadows.coloured(action.tone.g2)),
        child: Padding(
          padding: DS.all(14),
          child: wide
              ? Row(children: [art, Gap.h(14), Expanded(child: text)])
              : Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [art, Gap.v(8), text]),
        ),
      ),
    );
  }
}

class OwnerSegmentedTrack extends StatelessWidget {
  const OwnerSegmentedTrack({super.key, required this.labels, required this.selected, required this.onTap, this.badges, this.semanticLabels, this.margin});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onTap;
  final List<int>? badges;
  final List<String>? semanticLabels;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin ?? OwnerUi.cardMargin,
      child: Container(
        padding: DS.all(5),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(28), boxShadow: OwnerUi.shadow),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) Expanded(child: _cell(i)),
          ],
        ),
      ),
    );
  }

  Widget _cell(int i) {
    final on = i == selected;
    final count = (badges != null && i < badges!.length) ? badges![i] : 0;
    final semantics = semanticLabels?[i] ?? (count > 0 ? '${labels[i]}, $count' : labels[i]);
    return Tap3D(
      key: ValueKey('segment-$i'),
      onTap: () => onTap(i),
      selected: on,
      label: semantics,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(44)),
        alignment: Alignment.center,
        padding: DS.sym(h: 4),
        decoration: on ? BoxDecoration(gradient: OwnerUi.tone.gradient, borderRadius: DS.circular(22)) : null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(labels[i], maxLines: 1, style: Ink3D.text(13, FontWeight.w700, on ? DesignColors.onPrimary : Ink3D.body, letterSpacing: 0)),
              if (count > 0) ...[Gap.h(5), RoundIconButton3D.count(count > 99 ? '99+' : '$count')],
            ],
          ),
        ),
      ),
    );
  }
}

enum OwnerButtonKind { blue, line, white, danger, soft, gold, off }

class OwnerButton extends StatelessWidget {
  const OwnerButton({super.key, required this.label, required this.onTap, this.kind = OwnerButtonKind.blue, this.full = false, this.busy = false, this.semantics, this.fontSize, this.minHeight});

  final String label;
  final VoidCallback? onTap;
  final OwnerButtonKind kind;
  final bool full;
  final bool busy;
  final String? semantics;
  final double? fontSize;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final filled = kind == OwnerButtonKind.blue;
    final fill = switch (kind) {
      OwnerButtonKind.blue => null,
      OwnerButtonKind.soft => DesignColors.brandTint,
      OwnerButtonKind.gold => ProfileLook.gold,
      OwnerButtonKind.off => Ink3D.line,
      _ => DesignColors.surface,
    };
    final fg = switch (kind) {
      OwnerButtonKind.blue => DesignColors.onPrimary,
      OwnerButtonKind.danger => OwnerUi.dangerText,
      OwnerButtonKind.gold => Ink3D.title,
      OwnerButtonKind.off => Ink3D.grey,
      _ => DesignColors.primary,
    };
    final border = switch (kind) {
      OwnerButtonKind.line => Border.all(color: DesignColors.primary, width: DS.s(1.5)),
      OwnerButtonKind.danger => Border.all(color: OwnerUi.dangerLine, width: DS.s(1.5)),
      _ => null,
    };
    final live = onTap != null && !busy && kind != OwnerButtonKind.off;
    final text = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(label, maxLines: 1, style: Ink3D.text(fontSize ?? (full ? 14 : 12.5), FontWeight.w700, fg, letterSpacing: 0)),
    );
    final dim = !live && kind != OwnerButtonKind.off;
    final button = Semantics(
      button: true,
      enabled: live,
      label: semantics ?? label,
      excludeSemantics: true,
      onTap: live ? onTap : null,
      child: PressScale(
        enabled: live,
        child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: live ? onTap : null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(48), minWidth: DS.s(48)),
          child: Center(
            widthFactor: full ? null : 1,
            heightFactor: 1,
            child: Container(
              width: full ? double.infinity : null,
              constraints: BoxConstraints(minHeight: DS.s(minHeight ?? (full ? 46 : 38))),
              padding: DS.sym(h: 14, v: 8),
              decoration: BoxDecoration(
                gradient: filled ? OwnerUi.tone.gradient : null,
                color: fill,
                borderRadius: DS.circular(24),
                border: border,
                boxShadow: filled ? ApprovedShadows.coloured(OwnerUi.tone.g2) : (kind == OwnerButtonKind.white ? OwnerUi.shadow : null),
              ),
              child: Center(widthFactor: full ? null : 1, heightFactor: 1, child: text),
            ),
          ),
        ),
        ),
      ),
    );
    return dim ? Opacity(opacity: Alpha.v45, child: button) : button;
  }
}
