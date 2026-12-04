import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/taxi_status_look.dart';
import 'package:flutter/material.dart';

class TaxiRatingCard extends StatelessWidget {
  const TaxiRatingCard({super.key, required this.stars, required this.onStar});

  final int stars;
  final ValueChanged<int> onStar;

  @override
  Widget build(BuildContext context) => FittedBox(
        key: const ValueKey('taxi_rating_card'),
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++) ...[
              if (i > 1) Gap.h(8),
              Tap3D(
                tapKey: ValueKey('rate_star_$i'),
                label: '$i',
                onTap: () => onStar(i),
                child: Icon(Icons.star, size: DS.s(46), color: i <= stars ? TaxiStatusLook.star : TaxiStatusLook.holdFill),
              ),
            ],
          ],
        ),
      );
}
