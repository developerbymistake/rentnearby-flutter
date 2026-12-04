import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../owner_core/look/owner_look.dart';
import '../../owner_core/ui/owner_ui.dart';

/// Pushed driver page: plain back header over the owner page gradient.
class TaxiPlainPage extends StatelessWidget {
  const TaxiPlainPage({super.key, required this.title, required this.child, this.subtitle, this.onBack, this.trailing, this.keepTrailing = false});

  final bool keepTrailing;

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: OwnerUi.headerFill,
        body: OwnerPlainFrame(
          title: title,
          subtitle: subtitle,
          onBack: onBack ?? () => Navigator.of(context).maybePop(),
          showIcons: false,
          trailing: trailing,
          keepTrailing: keepTrailing,
          child: child,
        ),
      );
}

/// Art in a white circle with its words, for empty and failed pages.
class TaxiStateCircle extends StatelessWidget {
  const TaxiStateCircle({super.key, required this.art, this.title, this.body, this.action, this.onAction, this.actionKey});

  final String art;
  final String? title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final t = title;
    final b = body;
    final a = action;
    return Padding(
      padding: DS.sym(h: 14, v: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: DS.s(112),
              height: DS.s(112),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: OwnerUi.shadow),
              child: ExcludeSemantics(child: Art3D(asset: art, size: 72, shadowBlur: 6, shadowOffset: const Offset(3, 5))),
            ),
          ),
          if (t != null) ...[
            Gap.v(12),
            Text(t, textAlign: TextAlign.center, style: Ink3D.text(20, FontWeight.w700, Ink3D.title)),
          ],
          if (b != null) ...[
            Gap.v(8),
            Text(b, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.copy)),
          ],
          if (a != null) ...[
            Gap.v(16),
            Center(child: OwnerButton(key: actionKey, label: a, onTap: onAction)),
          ],
        ],
      ),
    );
  }
}

abstract final class TaxiTagInk {
  static const Color blue = DesignColors.primary;
  static const Color amber = OwnerLook.amber;
  static Color get green => ListingTone.forest.text;
  static Color get red => ListingPalette.coral.text;
  static Color get grey => Ink3D.grey;
}

/// A status as a coloured dot and words. It is not a button.
class TaxiDotTag extends StatelessWidget {
  const TaxiDotTag({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: DS.s(8), height: DS.s(8), decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          Gap.h(6),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(11.5, FontWeight.w700, color, letterSpacing: 0))),
        ],
      );
}

/// "Pickup · Sightseeing 1 day · Drop" as one wrapping line.
class TaxiDotLine extends StatelessWidget {
  const TaxiDotLine({super.key, required this.parts, required this.style, this.alignment = WrapAlignment.start});

  final WrapAlignment alignment;

  final List<String> parts;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: alignment,
        spacing: DS.gh(6),
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) ExcludeSemantics(child: Text('·', style: style)),
            Text(parts[i], style: style),
          ],
        ],
      );
}
