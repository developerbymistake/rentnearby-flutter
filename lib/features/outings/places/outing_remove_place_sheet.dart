import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/trip_customize_look.dart';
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
    return SheetFrame(
      tone: tone,
      art: ListingArt.clipboard,
      size: SheetSize.confirm,
      title: '${OutingStrings.remove} ${place.name}?',
      subtitle: dayLabel,
      footer: PillButtonRow(
        children: [
          WhitePillButton(tone: tone, label: OutingStrings.cancel, neutral: true, onTap: () => Navigator.pop(context, false)),
          GradientPillButton(
            key: confirmKey,
            tone: ListingTone.coral,
            label: OutingStrings.remove,
            shadows: TripCustomizeLook.removeShadow,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
      child: Container(
        padding: DS.sym(h: 12, v: 10),
        decoration: BoxDecoration(color: Form3D.fill, borderRadius: DS.circular(16)),
        child: Row(
          children: [
            Art3D(asset: TripSpotLook.assetOf(place.category.toLowerCase()), size: 36, shadowBlur: 2, shadowOffset: const Offset(1, 3)),
            Gap.h(10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(14, FontWeight.w600, Ink3D.title)),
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
