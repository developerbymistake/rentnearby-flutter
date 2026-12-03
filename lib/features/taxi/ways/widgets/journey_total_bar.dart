import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_journeys.dart';
import '../../../../models/browse_item.dart';
import '../taxi_ways_strings.dart';

class JourneyTotalBar extends StatelessWidget {
  final int total;

  const JourneyTotalBar({super.key, required this.total});

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.coral;
    return JourneyDock3D(
      children: [
        Row(children: [
          Expanded(
            child: Text(
              TaxiWaysStrings.listedFares,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, height: 1.35),
            ),
          ),
          Gap.h(12),
          Text(BrowseItem.inr(total), style: Ink3D.text(26, FontWeight.w700, tone.text)),
        ]),
        Gap.v(12),
        const JourneyPayLine(TaxiWaysStrings.payLine),
      ],
    );
  }
}
