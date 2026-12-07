import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../../utils/app_toast.dart';
import '../../controllers/outing_places_controller.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../../places/outing_places_list.dart';
import 'outing_section_card.dart';

/// Places of a plan (frames 10b empty, 13 with places): numbered list, "+ Add" and "+ Add a day (optional)" for the
/// owner; members read the list. Off (no pills, no handle) while the plan is locked or read-only.
class OutingPlacesCard extends StatelessWidget {
  const OutingPlacesCard({super.key, required this.places, required this.kind, required this.canEdit, required this.onAdd, required this.onDays});

  final OutingPlacesController places;
  final OutingKind kind;
  final bool canEdit;
  final VoidCallback onAdd;
  /// Null for a ride: it has one date, so no day labels.
  final VoidCallback? onDays;

  static const Key cardKey = ValueKey('outing_places_card');
  static const Key addKey = ValueKey('outing_places_add');
  static const Key daysKey = ValueKey('outing_places_days');
  static const Key emptyKey = ValueKey('outing_places_empty');

  void _add() {
    if (places.atCap) {
      AppToast.info(OutingStrings.placesCap(kind));
      return;
    }
    onAdd();
  }

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.tone(kind);
    return OutingSectionCard(
      key: cardKey,
      title: OutingStrings.places,
      action: canEdit ? OutingPill(key: addKey, label: OutingStrings.add, tone: tone, onTap: _add) : null,
      child: Obx(() {
        final items = places.items.toList();
        final st = places.state.value;
        if (items.isEmpty && st == PlacesLoad.loading) {
          return Column(children: [SkeletonBox(height: DS.s(72), borderRadius: DS.circular(18)), Gap.v(12), SkeletonBox(height: DS.s(72), borderRadius: DS.circular(18))]);
        }
        if (items.isEmpty && st == PlacesLoad.failed) {
          return StateCard.error(title: places.loadError ?? OutingStrings.failed, actionLabel: OutingStrings.retry, onAction: () => places.load(force: true), padding: EdgeInsets.zero);
        }
        if (items.isEmpty) return const _EmptyPlaces(key: emptyKey);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            OutingPlacesList(
              places: items,
              tone: tone,
              onReorder: canEdit ? places.reorder : null,
              onReorderEnd: canEdit ? places.flush : null,
            ),
            if (canEdit && onDays != null) _AddDayRow(key: daysKey, tone: tone, onTap: onDays!),
          ],
        );
      }),
    );
  }
}

class _EmptyPlaces extends StatelessWidget {
  const _EmptyPlaces({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(t: 6),
        child: Column(
          children: [
            ExcludeSemantics(child: Art3D(asset: ListingArt.compass, size: 84, shadowOffset: const Offset(5, 8), shadowBlur: 6, shadowAlpha: 0.22)),
            Gap.v(6),
            Text(OutingStrings.noPlacesTitle, textAlign: TextAlign.center, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
            Gap.v(2),
            Text(OutingStrings.noPlacesLine, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
          ],
        ),
      );
}

/// Dashed "+ Add a day (optional)" row (mock `.dayb`) = the existing dashed add row look.
class _AddDayRow extends StatelessWidget {
  const _AddDayRow({super.key, required this.tone, required this.onTap});

  final ListingTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(t: 4),
        child: DashedAddRow3D(label: OutingStrings.addDay, tone: tone, onTap: onTap, margin: EdgeInsets.zero),
      );
}
