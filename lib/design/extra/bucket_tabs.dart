import 'package:flutter/material.dart';

import '../design.dart';

class BucketTabItem {
  const BucketTabItem({required this.art, required this.label, this.semantics, this.key});

  final String art;
  final String label;
  final String? semantics;
  final Key? key;
}

/// One line of art tabs in the Friends page style (Enquiries, Trip leads).
class BucketTabs extends StatelessWidget {
  const BucketTabs({super.key, required this.items, required this.selected, required this.onTap, this.margin});

  final List<BucketTabItem> items;
  final int selected;
  final ValueChanged<int> onTap;

  /// Scaled (use DS.gapInsets). Null = 18, 8, 18, 4.
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin ?? DS.gapInsets(l: 18, t: 8, r: 18, b: 4),
        padding: DS.insets(l: 6, t: 12, r: 6, b: 8),
        decoration: BoxDecoration(
          color: DesignColors.surface,
          borderRadius: DS.circular(28),
          boxShadow: DS.shadows(const [BoxShadow(color: DesignColors.brandNavy18, offset: Offset(1.1, 4), blurRadius: 16)]),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(child: _BucketTab(key: items[i].key, item: items[i], on: i == selected, onTap: () => onTap(i))),
          ],
        ),
      );
}

class _BucketTab extends StatelessWidget {
  const _BucketTab({super.key, required this.item, required this.on, required this.onTap});

  final BucketTabItem item;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        selected: on,
        label: item.semantics ?? item.label,
        exclude: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: DS.s(50),
              height: DS.s(50),
              padding: DS.all(9),
              decoration: BoxDecoration(
                color: on ? null : DesignColors.brandTint,
                gradient: on ? ListingTone.indigo.gradient : null,
                borderRadius: DS.circular(18),
                boxShadow: on ? DS.shadows(const [BoxShadow(color: DesignColors.brandRoyal50, offset: Offset(1.1, 6), blurRadius: 12)]) : null,
              ),
              child: Image.asset(item.art, fit: BoxFit.contain),
            ),
            Gap.v(7),
            Padding(
              padding: DS.sym(h: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  item.label,
                  maxLines: 1,
                  softWrap: false,
                  style: Ink3D.text(12, on ? FontWeight.w700 : FontWeight.w600, on ? DesignColors.brandNavy : Ink3D.sub, letterSpacing: 0),
                ),
              ),
            ),
            Gap.v(5),
            Container(
              width: DS.s(22),
              height: DS.s(4),
              decoration: BoxDecoration(color: on ? DesignColors.brandRoyal : null, borderRadius: DS.circular(2)),
            ),
          ],
        ),
      );
}
