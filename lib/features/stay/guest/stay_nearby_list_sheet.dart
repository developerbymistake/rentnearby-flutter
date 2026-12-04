import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../config/app_insets.dart';
import '../../../config/app_routes.dart';
import '../../../design/design.dart';
import '../../../models/browse_item.dart';
import '../models/stay_nearby_model.dart';
import 'stay_guest_controller.dart';

class StayNearbyRow extends StatelessWidget {
  const StayNearbyRow({super.key, required this.stay, required this.index, this.onOpen});

  final StayNearbyModel stay;
  final int index;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final url = stay.thumbnailUrl;
    final hasPhoto = url != null && url.isNotEmpty;
    final place = [stay.cityName, stay.districtName].where((e) => e != null && e.isNotEmpty).join(', ');
    final price = stay.minPricePerNight;
    final facts = [
      if (stay.stayTypeName != null && stay.stayTypeName!.isNotEmpty) stay.stayTypeName!,
      if (stay.maxGuests != null) '${stay.maxGuests} guests',
    ].join(' · ');
    final grey = Ink3D.text(12, FontWeight.w500, Ink3D.sub, letterSpacing: 0, height: 1.35);
    final open = onOpen ?? () => Get.toNamed(AppRoutes.stayDetail, arguments: {'id': stay.id, 'distanceKm': stay.distanceKm});
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.6,
      child: PlainCard(
        onTap: open,
        padding: DS.all(12),
        child: Row(
          children: [
            SizedBox(
              width: DS.s(56),
              height: DS.s(56),
              child: hasPhoto
                  ? KitPhoto(url: url, width: DS.s(56), height: DS.s(56), radius: DS.circular(16))
                  : const Art3D(asset: ListingArt.stay, size: 56),
            ),
            Gap.h(12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: DS.gh(6),
                    runSpacing: DS.gv(4),
                    children: [
                      const CalmChip('FOR STAY', palette: ListingPalette.indigo, kind: CalmChipKind.tag),
                      if (stay.isFeatured) const CalmChip('Featured', palette: ListingPalette.indigo, kind: CalmChipKind.solid),
                    ],
                  ),
                  Gap.v(4),
                  Text(stay.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, height: 1.25)),
                  if (place.isNotEmpty) Text(place, maxLines: 1, overflow: TextOverflow.ellipsis, style: grey),
                  if (facts.isNotEmpty) Text(facts, maxLines: 2, overflow: TextOverflow.ellipsis, style: grey),
                  Text('${stay.distanceKm.toStringAsFixed(1)} km away', style: grey),
                ],
              ),
            ),
            Gap.h(8),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: DS.s(96)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('FROM', style: grey),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(price != null ? BrowseItem.inr(price) : 'On request', maxLines: 1, style: Ink3D.text(18, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0)),
                  ),
                  if (price != null) Text('/night', style: grey),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StayNearbyListSheet extends StatelessWidget {
  const StayNearbyListSheet({super.key, required this.guest, required this.scrollController, required this.sheetContext});

  final StayGuestController guest;
  final ScrollController scrollController;
  final BuildContext sheetContext;

  static Future<void> show(BuildContext context, StayGuestController guest) {
    return SheetFrame.show<void>(
      context,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (sheetContext, controller) =>
            StayNearbyListSheet(guest: guest, scrollController: controller, sheetContext: sheetContext),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: DesignColors.scaffold, borderRadius: DS.br(CardRadius.sheet), boxShadow: DS.shadows(DesignShadows.top)),
      child: Column(
        children: [
          Container(
            width: DS.s(36),
            height: DS.s(4),
            margin: EdgeInsets.only(top: DS.s(10), bottom: DS.s(14)),
            decoration: BoxDecoration(color: DesignColors.tint(DesignColors.textGrey, Alpha.half), borderRadius: DS.circular(2)),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(DS.s(KitMetrics.gutter), 0, DS.s(KitMetrics.gutter), DS.s(12)),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Obx(() {
                  final count = guest.nearbyStays.length;
                  return Text(
                    '$count Stay${count == 1 ? '' : 's'} Nearby',
                    style: Ink3D.text(24, FontWeight.w700, Ink3D.title, height: 1.2),
                  );
                })),
                PressScale(
                  child: SizedBox(
                    width: DS.s(KitMetrics.touch),
                    height: DS.s(KitMetrics.touch),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      splashColor: DesignColors.splash,
                      highlightColor: Colors.transparent,
                      onTap: () => Navigator.pop(sheetContext),
                      child: Center(
                        child: Container(
                          width: DS.s(28),
                          height: DS.s(28),
                          decoration: const BoxDecoration(color: DesignColors.scaffold, shape: BoxShape.circle),
                          child: Icon(Icons.close_rounded, size: DS.s(16), color: DesignColors.textStrong),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Obx(() {
              final items = guest.nearbyStays.toList();
              return ListView.builder(
                controller: scrollController,
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.only(bottom: DS.gv(16) + AppInsets.bottomViewPadding(context)),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final row = StayNearbyRow(key: ValueKey(items[i].id), stay: items[i], index: i);
                  return i >= 10 ? row : KitCardEntrance(index: i, child: row);
                },
              );
            }),
          ),
        ],
      ),
    );
  }
}
