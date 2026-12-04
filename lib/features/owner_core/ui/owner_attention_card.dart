import 'package:flutter/material.dart';

import '../../../design/design.dart';

/// One "Needs attention" row as its own card: tinted art, title and line, then a full width button.
class OwnerAttentionCard extends StatelessWidget {
  const OwnerAttentionCard({
    super.key,
    required this.art,
    required this.tint,
    required this.title,
    this.sub,
    this.onTap,
    this.semantics,
    this.buttonKey,
    this.buttonLabel,
    this.onButton,
    this.busy = false,
  });

  final String art;
  final Color tint;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final String? semantics;
  final Key? buttonKey;

  /// Null = the row has no button.
  final String? buttonLabel;
  final VoidCallback? onButton;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final line = sub;
    final label = buttonLabel;
    final head = Row(
      children: [
        Container(
          width: DS.s(52),
          height: DS.s(52),
          decoration: BoxDecoration(color: tint, borderRadius: DS.circular(18)),
          child: Center(child: ExcludeSemantics(child: Art3D(asset: art, size: 38, shadowBlur: 4, shadowOffset: const Offset(3, 4)))),
        ),
        Gap.h(12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Ink3D.text(15, FontWeight.w500, Ink3D.title, height: 1.3, letterSpacing: 0)),
              if (line != null)
                Padding(
                  padding: EdgeInsets.only(top: DS.gv(3)),
                  child: Text(line, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, height: 1.35, letterSpacing: 0)),
                ),
            ],
          ),
        ),
      ],
    );
    return PlainCard(
      padding: DS.all(16),
      onTap: onTap,
      semanticsLabel: semantics,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          head,
          if (label != null) ...[
            Gap.v(12),
            GradientPillButton(key: buttonKey, tone: ListingTone.indigo, label: label, loading: busy, onTap: busy ? null : onButton),
          ],
        ],
      ),
    );
  }
}
