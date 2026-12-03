import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/extra/ext_chat.dart';
import '../outing_strings.dart';

/// Plain header of My Trips / My Events, laid out like the Friends page: back, big title, "Your journeys".
class MyOutingsHeader extends StatelessWidget {
  const MyOutingsHeader({super.key, required this.title, required this.onBack});

  final String title;
  final VoidCallback onBack;

  static Widget _line(String text, TextStyle style) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, softWrap: false, style: style),
      );

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(18), 0),
        child: Row(
          children: [
            ChatRoundButton3D(icon: Icons.chevron_left_rounded, onTap: onBack, tooltip: 'Back', tone: ListingTone.indigo, size: HeaderButton3D.size, scaled: false),
            Gap.h(12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: _line(title, Ink3D.text(narrow ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2))),
                  _line(OutingStrings.tripsHeaderKicker, Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
