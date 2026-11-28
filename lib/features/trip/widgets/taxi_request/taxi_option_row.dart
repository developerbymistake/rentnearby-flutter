import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/trip_customize_look.dart';
import 'package:bakhli/design/extra/trip_plan_look.dart';
import 'package:flutter/material.dart';

import 'taxi_request_look.dart';

class TaxiOptionRow extends StatelessWidget {
  const TaxiOptionRow({super.key, required this.title, required this.selected, required this.onTap, this.sub, this.chip});

  final String title;
  final String? sub;
  final String? chip;
  final bool selected;
  final VoidCallback onTap;

  static TextStyle titleStyle() => Ink3D.text(14, FontWeight.w600, Ink3D.title, letterSpacing: 0);

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    final s = sub;
    final c = chip;
    return Padding(
      padding: EdgeInsets.only(bottom: DS.gv(10)),
      child: Tap3D(
        onTap: onTap,
        selected: selected,
        label: [title, if (s != null) s, if (c != null) c].join(', '),
        exclude: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: BoxConstraints(minHeight: DS.s(56)),
          padding: DS.sym(h: 14, v: 12),
          decoration: BoxDecoration(
            color: DesignColors.surface,
            borderRadius: DS.br(TripCustomizeLook.errorRadius),
            border: Border.all(color: selected ? tone.g2 : DesignColors.surface, width: DS.s(2)),
            boxShadow: DS.shadows(TaxiRequestLook.dayRow),
          ),
          child: Row(
            children: [
              _Radio(on: selected),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle()),
                    if (s != null) Text(s, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, TripLook.mutedText, letterSpacing: 0)),
                  ],
                ),
              ),
              if (c != null) ...[
                Gap.h(8),
                Container(
                  padding: DS.sym(h: 12, v: 4),
                  decoration: BoxDecoration(color: ListingPalette.indigo.tint, borderRadius: DS.circular(10)),
                  child: Text(c, style: Ink3D.text(12.5, FontWeight.w700, tone.text, letterSpacing: 0)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    return Container(
      width: DS.s(22),
      height: DS.s(22),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: on ? tone.g2 : ListingPalette.indigo.line, width: DS.s(2)),
      ),
      child: on ? Container(width: DS.s(11), height: DS.s(11), decoration: BoxDecoration(color: tone.g2, shape: BoxShape.circle)) : null,
    );
  }
}
