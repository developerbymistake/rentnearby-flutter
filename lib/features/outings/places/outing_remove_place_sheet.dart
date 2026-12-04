import 'package:bakhli/design/design.dart';
import 'package:flutter/material.dart';

import '../outing_strings.dart';
import '../models/outing_places.dart';

/// Confirm before a place leaves the plan (the customize board's remove sheet, on the new place model).
class OutingRemovePlaceSheet extends StatelessWidget {
  final OutingPlace place;
  final String dayLabel;

  const OutingRemovePlaceSheet({super.key, required this.place, required this.dayLabel});

  static const Key confirmKey = ValueKey('outing-remove-confirm');

  static Future<bool> show(BuildContext context, {required OutingPlace place, required String dayLabel}) async =>
      await SheetFrame.show<bool>(context, builder: (_) => OutingRemovePlaceSheet(place: place, dayLabel: dayLabel)) ?? false;

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    return ArtSheet(
      tone: tone,
      art: ListingArt.clipboard,
      artSize: 74,
      grip: false,
      title: '${OutingStrings.remove} ${place.name}?',
      body: dayLabel,
      actions: [
        PillButtonRow(
          stackUnder: 200,
          children: [
            WhitePillButton(tone: tone, label: OutingStrings.cancel, neutral: true, height: 56, onTap: () => Navigator.pop(context, false)),
            GradientPillButton(key: confirmKey, tone: tone, label: OutingStrings.remove, danger: true, height: 56, onTap: () => Navigator.pop(context, true)),
          ],
        ),
      ],
      extra: Container(
        padding: DS.sym(h: 14, v: 12),
        decoration: BoxDecoration(color: Form3D.fill, borderRadius: DS.circular(18)),
        child: Row(
          children: [
            Art3D(asset: TripSpotLook.assetOf(place.category.toLowerCase()), size: 42, shadowBlur: 2, shadowOffset: const Offset(1, 3)),
            Gap.h(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(place.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w600, Ink3D.title)),
                  if (place.category.isNotEmpty)
                    Text(place.category, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
