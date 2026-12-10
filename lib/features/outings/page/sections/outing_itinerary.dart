import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../design/design.dart';
import '../../models/outing_places.dart';
import '../../outing_strings.dart';
import '../../places/drag/trip_spot_drag_scope.dart';
import '../../places/drag/trip_spot_drag_start.dart';
import '../../places/outing_date_chip.dart';
import '../../places/outing_place_row.dart';
import '../../places/outing_places_list.dart';

class OutingItineraryDay extends StatelessWidget {
  const OutingItineraryDay({
    super.key,
    required this.date,
    required this.places,
    required this.tone,
    required this.first,
    required this.last,
    this.onReorder,
    this.onReorderEnd,
  });

  final DateTime date;
  final List<OutingPlace> places;
  final ListingTone tone;
  final bool first;
  final bool last;
  final void Function(int from, int to)? onReorder;
  final VoidCallback? onReorderEnd;

  static double get _rail => DS.s(52);

  Widget _line({Alignment align = Alignment.topLeft, double part = 1}) => Positioned(
        left: (_rail - DS.s(2)) / 2,
        width: DS.s(2),
        top: 0,
        bottom: 0,
        child: FractionallySizedBox(alignment: align, heightFactor: part, child: ColoredBox(color: tone.g2.withValues(alpha: Alpha.scrim))),
      );

  Widget _header() {
    final count = places.length;
    return Stack(
      children: [
        if (!first) _line() else _line(align: Alignment.bottomLeft, part: 0.5),
        Padding(
          padding: DS.gapInsets(t: first ? 0 : 10, b: 4),
          child: Row(
            children: [
              OutingDateChip(date: date, tone: tone),
              Gap.h(14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(OutingDateChip.weekdays[date.weekday - 1], style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                    if (count > 0) ...[
                      Gap.v(2),
                      Text(OutingStrings.placeCount(count), style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, height: 1.35, letterSpacing: 0)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stop({required Widget dot, required Widget child, required bool end, double minHeight = 56}) => Stack(
        children: [
          _line(part: end ? 0.5 : 1),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: DS.s(minHeight)),
            child: Row(children: [SizedBox(width: _rail, child: Center(child: dot)), Gap.h(14), Expanded(child: child)]),
          ),
        ],
      );

  Widget _thumb(OutingPlace p) {
    final art = Center(child: Art3D(asset: TripSpotLook.assetOf(p.category.toLowerCase()), size: 36, shadowBlur: 2, shadowOffset: const Offset(1, 3)));
    final url = p.imageUrl;
    return SizedBox(
      width: DS.s(44),
      height: DS.s(44),
      child: url == null || url.isEmpty
          ? art
          : ClipRRect(borderRadius: DS.circular(14), child: Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => art)),
    );
  }

  Widget _place(BuildContext context, int i, {bool lifted = false}) {
    final p = places[i];
    final reorder = onReorder;
    final body = Padding(
      padding: DS.sym(v: 6),
      child: Row(
        children: [
          _thumb(p),
          Gap.h(12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                if (p.category.isNotEmpty) ...[
                  Gap.v(2),
                  Text(p.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, height: 1.35, letterSpacing: 0)),
                ],
              ],
            ),
          ),
          if (reorder != null) TripSpotDragStart(index: i, onLift: (_) => TripDragHaptics.lift(), child: OutingPlaceRow.handleIcon()),
        ],
      ),
    );
    void move(int to) {
      reorder!(i, to);
      onReorderEnd?.call();
    }

    return Semantics(
      key: OutingPlacesList.rowKey(p.spotId),
      container: true,
      customSemanticsActions: {
        if (reorder != null && i > 0) CustomSemanticsAction(label: WidgetsLocalizations.of(context).reorderItemUp): () => move(i - 1),
        if (reorder != null && i < places.length - 1) CustomSemanticsAction(label: WidgetsLocalizations.of(context).reorderItemDown): () => move(i + 2),
      },
      child: _stop(
        end: last && i == places.length - 1,
        dot: Container(
          width: DS.s(12),
          height: DS.s(12),
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: tone.gradient, border: Border.all(color: Colors.white, width: DS.s(2))),
        ),
        child: lifted ? DecoratedBox(decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(18), boxShadow: FlowLook.cardSelected(tone)), child: body) : body,
      ),
    );
  }

  Widget _list(BuildContext context) {
    final reorder = onReorder;
    if (reorder == null) return Column(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < places.length; i++) _place(context, i)]);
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
      proxyDecorator: (child, index, animation) => Material(type: MaterialType.transparency, child: _place(context, index, lifted: true)),
      itemBuilder: (context, i) => KeyedSubtree(key: ValueKey(places[i].spotId), child: _place(context, i)),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _header(),
          if (places.isEmpty)
            _stop(
              end: last,
              minHeight: 44,
              dot: Container(
                width: DS.s(12),
                height: DS.s(12),
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white, border: Border.all(color: tone.g2.withValues(alpha: Alpha.scrim), width: DS.s(2))),
              ),
              child: Text(OutingStrings.noPlacesTitle, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
            )
          else
            _list(context),
        ],
      );
}
