import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/taxi_status_look.dart';
import 'package:flutter/material.dart';

import '../../../taxi_driver/widgets/taxi_page.dart';

/// Offer status of the taxi driver: a filled chip on the tab, a dot and words on the pushed pages.
class DriverStateChip extends StatelessWidget {
  const DriverStateChip({super.key, required this.label, this.muted = false, this.positive = false, this.info = false, this.flat = false, this.ink});

  final String label;
  final bool muted;
  final bool positive;
  final bool info;
  final bool flat;

  /// Dot colour when [flat]; else worked out from the flags.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    if (flat) {
      return TaxiDotTag(label: label, color: ink ?? (muted ? TaxiTagInk.grey : (positive ? TaxiTagInk.green : TaxiTagInk.blue)));
    }
    final coral = ListingPalette.coral;
    final bg = info ? ListingPalette.indigo.tint : (muted ? TaxiStatusLook.holdFill : (positive ? TaxiStatusLook.goodSoft : coral.tint));
    final fg = info ? ListingPalette.indigo.text : (muted ? TaxiStatusLook.holdText : (positive ? DesignColors.goodInk : coral.text));
    return Container(
      padding: DS.sym(h: 10, v: 3),
      decoration: BoxDecoration(color: bg, borderRadius: DS.circular(10)),
      child: Text(label, maxLines: 1, style: Ink3D.text(11.5, FontWeight.w700, fg, height: 1.5, letterSpacing: 0)),
    );
  }
}
