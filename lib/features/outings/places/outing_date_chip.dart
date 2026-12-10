import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../create/outing_draft.dart';

class OutingDateChip extends StatelessWidget {
  const OutingDateChip({super.key, required this.date, required this.tone});

  final DateTime date;
  final ListingTone tone;

  static const List<String> weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  @override
  Widget build(BuildContext context) => Container(
        width: DS.s(52),
        constraints: BoxConstraints(minHeight: DS.s(56)),
        padding: DS.sym(v: 6),
        decoration: BoxDecoration(gradient: tone.gradient, borderRadius: DS.circular(18)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${date.day}', style: Ink3D.text(18, FontWeight.w700, Colors.white, height: 1.15, letterSpacing: 0)),
            Text(CreateFormats.month(date.month), style: Ink3D.text(12.5, FontWeight.w600, Colors.white, height: 1.2, letterSpacing: 0)),
          ],
        ),
      );
}
