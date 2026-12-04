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
      child: Sheet3D(
        tone: OwnerLook.blue.tone,
        grip: true,
        showClose: false,
        footer: StackedActions(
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
            SheetLinkButton(label: OwnerSharedStrings.notNow, onTap: () => Navigator.of(context).pop()),
          ],
        ),
        // The title scrolls with the body so large text is never cut.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ArtSheetBody(
              title: spec.title,
              art: spec.art ?? ListingArt.locked,
              body: spec.body,
              extra: Container(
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
            ),
            if (spec.tip != null) ...[
              Gap.v(12),
              Text(spec.tip!, textAlign: TextAlign.center, style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, height: 1.45, letterSpacing: 0)),
            ],
            Gap.v(8),
          ],
        ),
      ),
    );
  }
}
