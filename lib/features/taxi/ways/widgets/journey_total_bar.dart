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
    return JourneyDock3D(
      children: [
        Container(
          padding: DS.sym(h: 18, v: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [DesignColors.brandRoyal, DesignColors.brandNavy]),
            borderRadius: DS.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(BrowseItem.inr(total), style: Ink3D.text(30, FontWeight.w700, DesignColors.onPrimary))),
              Text(TaxiWaysStrings.listedFares, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w400, DesignColors.onPrimary, height: 1.35)),
            ],
          ),
        ),
        Gap.v(10),
        const JourneyPayLine(TaxiWaysStrings.payLine),
      ],
    );
  }
}
