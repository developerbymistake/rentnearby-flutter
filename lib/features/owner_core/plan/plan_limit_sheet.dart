import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../look/owner_look.dart';
import '../strings/owner_shared_strings.dart';
import 'gate_keys.dart';
import 'plan_gate.dart';

class PlanLimitSheet extends StatelessWidget {
  const PlanLimitSheet({super.key, required this.spec});

  final GateSpec spec;

  static Future<void> show(BuildContext context, GateSpec spec) =>
      SheetFrame.show<void>(context, builder: (_) => PlanLimitSheet(spec: spec));

  Widget _kv(String label, String value, {String? sub}) => Padding(
        padding: DS.sym(v: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Ink3D.text(13, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
            Gap.h(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(value,
                      textAlign: TextAlign.end,
                      style: Ink3D.text(13, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                  if (sub != null) Text(sub, textAlign: TextAlign.end, style: Ink3D.text(11, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final r in spec.rows) _kv(r.label, r.value, sub: r.sub),
      _kv(OwnerSharedStrings.plusPrice, PlanGate.priceLine(taxi: spec.taxi)),
    ];
    return KeyedSubtree(
      key: GateKeys.sheet,
      // artRight with no art draws the grab handle; the title scrolls with the body so large text is never cut.
      child: Sheet3D(
        tone: OwnerLook.blue.tone,
        artRight: true,
        showClose: false,
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PrimaryButton(
              key: GateKeys.seePlus,
              label: OwnerSharedStrings.seePlus,
              tone: OwnerLook.blue.kit,
              onPressed: () {
                Navigator.of(context).pop();
                PlanGate.seePlus();
              },
            ),
            Gap.v(6),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(OwnerSharedStrings.notNow, style: Ink3D.text(14, FontWeight.w600, Ink3D.grey)),
              ),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(header: true, child: Text(spec.title, style: Ink3D.text(24, FontWeight.w700, Ink3D.title, height: 1.2))),
            Gap.v(6),
            Text(spec.body, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, height: 1.45)),
            Gap.v(14),
            Center(child: ExcludeSemantics(child: Art3D(asset: spec.art ?? ListingArt.locked, size: 72))),
            Gap.v(14),
            Container(
              padding: DS.sym(h: 14),
              decoration: BoxDecoration(border: Border.all(color: Ink3D.line), borderRadius: DS.br(CardRadius.tile)),
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, color: Ink3D.line),
                    rows[i],
                  ],
                ],
              ),
            ),
            if (spec.tip != null) ...[
              Gap.v(12),
              Text(spec.tip!, style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, height: 1.45, letterSpacing: 0)),
            ],
            Gap.v(8),
          ],
        ),
      ),
    );
  }
}
