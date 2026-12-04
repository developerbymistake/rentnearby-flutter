import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/tone_segment_control.dart';
import '../models/taxi_ways_models.dart';
import '../taxi_ways_strings.dart';

class WaysSortChips extends StatelessWidget {
  final WaysSort value;
  final ValueChanged<WaysSort> onChanged;

  const WaysSortChips({super.key, required this.value, required this.onChanged});

  static const _values = [WaysSort.fewestCars, WaysSort.lowestPrice];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          TaxiWaysStrings.sortLabel,
          style: FitnessAppTheme.caption.copyWith(fontSize: DS.f(12), fontWeight: FontWeight.w600, color: DesignColors.textSecondary),
        ),
        Gap.h(10),
        Expanded(
          child: ToneSegmentControl(
            labels: const [TaxiWaysStrings.fewestCars, TaxiWaysStrings.lowestPrice],
            selected: _values.indexOf(value),
            tone: ListingTone.indigo,
            onTap: (i) {
              if (_values[i] != value) onChanged(_values[i]);
            },
          ),
        ),
      ],
    );
  }
}
