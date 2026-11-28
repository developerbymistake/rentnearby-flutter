import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

import '../../trip_strings_taxi_request.dart';

class TaxiStepDots extends StatelessWidget {
  const TaxiStepDots({super.key, required this.step, required this.count, required this.name});

  final int step;
  final int count;
  final String name;

  @override
  Widget build(BuildContext context) {
    const white = DesignColors.surface;
    final children = <Widget>[];
    for (var i = 0; i < count; i++) {
      final done = i < step;
      final current = i == step;
      children.add(Container(
        key: ValueKey('taxi_step_dot_$i'),
        width: DS.s(24),
        height: DS.s(24),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? DesignColors.success : (current ? white : DesignColors.tint(white, Alpha.v25)),
        ),
        child: done
            ? Icon(Icons.check_rounded, size: DS.s(16), color: white)
            : Text('${i + 1}', textScaler: TextScaler.noScaling, style: Ink3D.text(12.5, FontWeight.w700, current ? ListingTone.indigo.g2 : white, letterSpacing: 0)),
      ));
      if (i < count - 1) {
        children.add(Expanded(
          child: Container(
            height: DS.s(3),
            margin: DS.sym(h: 4),
            decoration: BoxDecoration(color: done ? DesignColors.success : DesignColors.tint(white, Alpha.v30), borderRadius: DS.circular(2)),
          ),
        ));
      }
    }
    return Semantics(
      label: TripStringsTaxiRequest.stepOf(step + 1, count, name),
      child: ExcludeSemantics(child: Row(key: const ValueKey('taxi_step_dots'), children: children)),
    );
  }
}
