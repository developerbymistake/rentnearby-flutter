import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../models/outing_places.dart';
import 'drag/trip_spot_drag_scope.dart';
import 'drag/trip_spot_drag_start.dart';
import 'outing_place_row.dart';

/// Flat numbered list of places (frame 13 and one day of D2). The owner drags by the handle at once (the instant
/// handle of the old day list, built-in reorderable list, no package); [onReorderEnd] is where the list is saved.
class OutingPlacesList extends StatelessWidget {
  const OutingPlacesList({
    super.key,
    required this.places,
    required this.tone,
    this.onReorder,
    this.onReorderEnd,
    this.menuFor,
    this.firstNumber = 1,
  });

  final List<OutingPlace> places;
  final ListingTone tone;

  /// Null for a member or a locked outing: no handle.
  final void Function(int from, int to)? onReorder;
  final VoidCallback? onReorderEnd;
  final Widget Function(OutingPlace place, int index)? menuFor;
  final int firstNumber;

  static Key rowKey(String spotId) => ValueKey('outing_place_$spotId');

  Widget _row(BuildContext context, int i, {bool lifted = false}) {
    final p = places[i];
    final reorder = onReorder;
    return OutingPlaceRow(
      key: rowKey(p.spotId),
      place: p,
      number: firstNumber + i,
      tone: tone,
      lifted: lifted,
      menu: menuFor?.call(p, i),
      handle: reorder == null
          ? null
          : TripSpotDragStart(
              index: i,
              onLift: (_) => TripDragHaptics.lift(),
              child: OutingPlaceRow.handleIcon(),
            ),
      onMoveUp: reorder == null || i == 0
          ? null
          : () {
              reorder(i, i - 1);
              onReorderEnd?.call();
            },
      onMoveDown: reorder == null || i == places.length - 1
          ? null
          : () {
              reorder(i, i + 2);
              onReorderEnd?.call();
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final reorder = onReorder;
    if (reorder == null) {
      return Column(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < places.length; i++) _row(context, i)]);
    }
    return ReorderableList(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: places.length,
      onReorder: (from, to) {
        TripDragHaptics.drop();
        reorder(from, to);
      },
      onReorderEnd: (_) => onReorderEnd?.call(),
      proxyDecorator: (child, index, animation) => Material(type: MaterialType.transparency, child: _row(context, index, lifted: true)),
      itemBuilder: (context, i) => KeyedSubtree(key: ValueKey(places[i].spotId), child: _row(context, i)),
    );
  }
}
