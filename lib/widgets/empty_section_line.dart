import 'package:flutter/material.dart';

import '../design/design.dart';

/// A section with no data keeps its heading; this one short line sits under it. No art, no button.
class EmptySectionLine extends StatelessWidget {
  const EmptySectionLine(this.text, {super.key, this.padding});

  final String text;

  /// Null = the side padding of `TitleRow3D`; pass `EdgeInsets.zero` inside a card.
  final EdgeInsetsGeometry? padding;

  static TextStyle get style => Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0);

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding ?? DS.gapInsets(l: 18, r: 18, b: 8),
        child: SizedBox(width: double.infinity, child: Text(text, style: style)),
      );
}
