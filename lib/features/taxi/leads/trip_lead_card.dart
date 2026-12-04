import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_taxi_owner.dart';
import 'package:flutter/material.dart';

import '../../../design/tokens/owner_tokens.dart';

enum TripLeadAction { primary, outline, danger, link }

class TripLeadButton {
  const TripLeadButton({required this.label, required this.onTap, this.kind = TripLeadAction.outline});

  final String label;
  final VoidCallback onTap;
  final TripLeadAction kind;
}

enum TripLeadState { fresh, waiting, booked, closed }

/// White lead card: who, status line, the trip, the reply and the actions.
class TripLeadCard extends StatelessWidget {
  const TripLeadCard({
    super.key,
    required this.guest,
    required this.city,
    required this.status,
    required this.state,
    required this.summary,
    this.urgent,
    this.journey,
    this.places = '',
    this.detail,
    this.extra,
    this.onMenu,
    this.menuKey,
    this.buttons = const [],
    this.busy = false,
    this.highlighted = false,
  });

  static const double _pillFont = 13.5;

  final String guest;
  final String city;
  final String status;
  final TripLeadState state;
  final String summary;
  final String? urgent;
  final String? journey;
  final String places;
  final String? detail;
  final String? extra;
  final VoidCallback? onMenu;
  final Key? menuKey;
  final List<TripLeadButton> buttons;
  final bool busy;
  final bool highlighted;

  Color get _ink => switch (state) {
        TripLeadState.fresh => DesignColors.brandNavy,
        TripLeadState.waiting => OwnerTokens.amber,
        TripLeadState.booked => TaxiOwnerLook.live,
        TripLeadState.closed => Ink3D.grey,
      };

  Widget _line(String text, TextStyle style, {double top = 6}) => Padding(
        padding: EdgeInsets.only(top: DS.gv(top)),
        child: Text(text, style: style),
      );

  Widget _head() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(guest, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0)),
                if (city.isNotEmpty) Text(city, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              ],
            ),
          ),
          if (onMenu != null)
            Tooltip(
              message: 'More',
              excludeFromSemantics: true,
              child: Tap3D(
                onTap: onMenu,
                tapKey: menuKey,
                label: 'More',
                exclude: true,
                child: SizedBox(
                  width: DS.s(48),
                  height: DS.s(48),
                  child: Center(
                    child: Container(
                      width: DS.s(40),
                      height: DS.s(40),
                      decoration: const BoxDecoration(color: DesignColors.brandTint, shape: BoxShape.circle),
                      child: Icon(Icons.more_vert_rounded, size: DS.s(22), color: DesignColors.brandNavy),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );

  Widget _status() {
    final u = urgent;
    return Padding(
      padding: EdgeInsets.only(top: DS.gv(4)),
      child: Row(
        children: [
          if (status.isNotEmpty) ...[
            Container(width: DS.s(7), height: DS.s(7), decoration: BoxDecoration(color: _ink, shape: BoxShape.circle)),
            Gap.h(6),
          ],
          Expanded(child: Text(status, style: Ink3D.text(12, FontWeight.w700, _ink, letterSpacing: 0))),
          if (u != null) ...[Gap.h(8), Text(u, style: Ink3D.text(12, FontWeight.w700, TaxiOwnerLook.rejected, letterSpacing: 0))],
        ],
      ),
    );
  }

  Widget _button(TripLeadButton b) => switch (b.kind) {
        TripLeadAction.primary => GradientPillButton(tone: ListingTone.indigo, label: b.label, height: 48, fontSize: _pillFont, loading: busy, onTap: b.onTap),
        _ => WhitePillButton(
            tone: ListingTone.indigo,
            label: b.label,
            height: 48,
            fontSize: _pillFont,
            danger: b.kind == TripLeadAction.danger,
            enabled: !busy,
            onTap: b.onTap,
          ),
      };

  @override
  Widget build(BuildContext context) {
    final j = journey;
    final d = detail;
    final x = extra;
    final row = [for (final b in buttons) if (b.kind != TripLeadAction.link) _button(b)];
    final links = [for (final b in buttons) if (b.kind == TripLeadAction.link) b];
    return PlainCard(
      border: highlighted ? DesignColors.brandRoyal : null,
      padding: DS.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _head(),
          _status(),
          if (summary.isNotEmpty) _line(summary, Ink3D.text(13, FontWeight.w600, Ink3D.title, height: 1.4, letterSpacing: 0)),
          if (j != null && j.isNotEmpty) _line(j, Ink3D.text(12, FontWeight.w700, DesignColors.brandNavy, letterSpacing: 0), top: 4),
          if (places.isNotEmpty) _line(places, Ink3D.text(12, FontWeight.w400, Ink3D.grey, height: 1.4, letterSpacing: 0), top: 4),
          if (x != null) _line(x, Ink3D.text(12.5, FontWeight.w500, Ink3D.sub, height: 1.35, letterSpacing: 0), top: 4),
          if (d != null)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(10)),
              child: Container(
                padding: DS.sym(h: 12, v: 9),
                decoration: BoxDecoration(color: DesignColors.brandTint, borderRadius: DS.circular(14)),
                child: Text(d, style: Ink3D.text(12.5, FontWeight.w600, DesignColors.brandNavy, height: 1.35, letterSpacing: 0)),
              ),
            ),
          if (row.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(12)),
              child: PillButtonRow(gap: 10, stackUnder: 240, children: row),
            ),
          for (final l in links)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(4)),
              child: Center(child: TextLink(label: l.label, tone: KitTone.danger, onTap: busy ? null : l.onTap)),
            ),
        ],
      ),
    );
  }
}
