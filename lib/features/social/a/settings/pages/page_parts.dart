import 'package:flutter/material.dart';

import '../../../../../design/design.dart';
import '../../profile/profile_look.dart';

/// Intro card of the help and guideline pages (mock `.lgi`).
class PageIntro extends StatelessWidget {
  const PageIntro(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: DS.gapInsets(l: 20, t: 12, r: 20, b: 14),
        padding: DS.sym(h: 18, v: 16),
        decoration: BoxDecoration(gradient: LinearGradient(colors: [DesignColors.brandTint, DesignColors.brandButton]), borderRadius: DS.circular(22)),
        child: Text(text, style: Ink3D.text(14, FontWeight.w400, Ink3D.body, height: 1.5, letterSpacing: 0)),
      );
}

/// One rule card with a clay picture (mock `.gc`); [danger] = the red money rule (`.gc.rd`).
class RuleCard extends StatelessWidget {
  const RuleCard({super.key, required this.art, required this.title, required this.line, this.danger = false});

  final String art;
  final String title;
  final String line;
  final bool danger;

  @override
  Widget build(BuildContext context) => Container(
        margin: DS.gapInsets(l: 20, r: 20, b: 10),
        padding: DS.all(14),
        decoration: BoxDecoration(
          color: danger ? ProfileLook.dangerFill : DesignColors.surface,
          borderRadius: DS.circular(20),
          border: danger ? Border.all(color: ProfileLook.dangerLine, width: DS.s(1.5)) : null,
          boxShadow: ProfileLook.cardShadow,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(child: Art3D(asset: art, size: 44, shadowBlur: 3, shadowOffset: const Offset(3, 5))),
            Gap.h(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Ink3D.text(15, FontWeight.w700, danger ? ProfileLook.dangerInk : Ink3D.title, letterSpacing: 0)),
                  Gap.v(2),
                  Text(line, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, height: 1.45, letterSpacing: 0)),
                ],
              ),
            ),
          ],
        ),
      );
}

/// The draft flag of a page whose text waits for the owner and a lawyer (mock `.draft`).
class DraftLine extends StatelessWidget {
  const DraftLine(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: DS.gapInsets(l: 20, t: 8, r: 20, b: 8),
        padding: DS.sym(h: 12, v: 6),
        decoration: BoxDecoration(color: ProfileLook.draftFill, borderRadius: DS.circular(12)),
        child: Text(text, textAlign: TextAlign.center, style: Ink3D.text(11.5, FontWeight.w600, ProfileLook.draftInk, letterSpacing: 0)),
      );
}
