import 'package:flutter/material.dart';

import '../design/design.dart';
import 'empty_section_line.dart';

/// An empty page: the same short line as [EmptySectionLine], centred a little above the middle of the screen.
class CenteredEmptyLine extends StatelessWidget {
  const CenteredEmptyLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: MediaQuery.sizeOf(context).height * 0.22),
        child: DefaultTextStyle.merge(textAlign: TextAlign.center, child: EmptySectionLine(text, padding: DS.sym(h: 22))),
      );
}
