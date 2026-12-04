import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../trip/widgets/hub/hub_art.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../outing_page_rules.dart';
import '../outing_page_strings.dart';
import 'outing_section_card.dart';

/// "Add to your trip · optional" for the owner and joined members: Stay + Taxi for a plan, Taxi only for an event
/// (mock 10b, E11, #triprem). [rows] says what each person gets. Rows are off while the outing is locked or read-only.
class AddToTripCard extends StatelessWidget {
  const AddToTripCard({super.key, required this.outing, required this.rows, required this.onStay, required this.onTaxi, this.enabled = true});

  final Outing outing;
  final List<ArrangeRow> rows;
  final VoidCallback onStay;
  final VoidCallback onTaxi;
  final bool enabled;

  static const Key stayKey = ValueKey('outing_add_stay');
  static const Key taxiKey = ValueKey('outing_add_taxi');

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.tone(outing.kind);
    return OutingSectionCard(
      title: OutingPageStrings.addToYour(outing.kind),
      titleTrailing: Padding(
        padding: DS.gapInsets(l: 8),
        child: Text(OutingPageStrings.optional, style: Ink3D.text(12, FontWeight.w600, Ink3D.grey, letterSpacing: 0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final r in rows)
            _Row(
              art: r.stay ? ListingArt.tent : HubArt.yellowTaxi,
              title: r.stay ? OutingPageStrings.stay : OutingPageStrings.taxi,
              line: r.line,
              action: OutingPill(key: r.stay ? stayKey : taxiKey, label: r.pill, tone: tone, onTap: enabled ? (r.stay ? onStay : onTaxi) : null),
            ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.art, required this.title, required this.line, required this.action});

  final String art;
  final String title;
  final String line;
  final Widget action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.sym(v: 8),
        child: Row(
          children: [
            ExcludeSemantics(child: Art3D(asset: art, size: 50, shadowOffset: const Offset(3, 5), shadowBlur: 4, shadowAlpha: 0.25)),
            Gap.h(12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                  Text(line, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                ],
              ),
            ),
            Gap.h(8),
            action,
          ],
        ),
      );
}
