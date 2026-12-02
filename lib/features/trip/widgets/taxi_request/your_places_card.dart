import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

import '../../../outings/outing_strings.dart';
import 'taxi_dates_strings.dart';
import 'taxi_switch.dart';

/// "Your places (N)" (frame 14d, mock `.shr`): the switch says whether the driver sees the plan's place names.
class YourPlacesCard extends StatelessWidget {
  const YourPlacesCard({super.key, required this.names, required this.count, required this.on, required this.onChanged, required this.tone});

  final List<String> names;
  final int count;
  final bool on;
  final ValueChanged<bool> onChanged;
  final ListingTone tone;

  static const Key switchKey = ValueKey('taxi_share_places');
  static const int _shown = 8;

  @override
  Widget build(BuildContext context) {
    final list = names.take(_shown).toList();
    final more = count - list.length;
    return Container(
      key: const ValueKey('taxi_your_places'),
      margin: DS.gapInsets(b: 14),
      padding: DS.sym(h: 16, v: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Color.lerp(Colors.white, tone.g2, 0.08)!, Color.lerp(Colors.white, tone.g2, 0.14)!]),
        borderRadius: DS.circular(20),
        border: Border.all(color: tone.g2.withValues(alpha: Alpha.v30), width: DS.s(2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(OutingStrings.yourPlaces(count), style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
              TaxiSwitch(key: switchKey, value: on, semanticsLabel: TaxiDatesStrings.sharePlacesLabel, onChanged: onChanged),
            ],
          ),
          if (list.isNotEmpty) ...[
            Gap.v(8),
            for (final n in list)
              Text('• $n', maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.body, height: 1.6, letterSpacing: 0)),
            if (more > 0) Text('+$more', style: Ink3D.text(13, FontWeight.w400, Ink3D.body, height: 1.6, letterSpacing: 0)),
          ],
          Gap.v(6),
          Text(OutingStrings.placesShared, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
        ],
      ),
    );
  }
}
