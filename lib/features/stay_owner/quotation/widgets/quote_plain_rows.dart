import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../widgets/stay_widgets.dart';
import 'quote_line_card.dart';

abstract final class QuoteHomeStrings {
  static const seeAll = 'See all';
  static const anyGuest = 'For any guest: walk-in, phone or app';
}

// Text-only rows (quotation row styles), no art tile.
class QuotePlainRow {
  const QuotePlainRow({required this.title, this.sub, this.trailing, this.onTap, this.semantics});

  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? semantics;
}

class QuotePlainRowsCard extends StatelessWidget {
  const QuotePlainRowsCard({super.key, required this.rows, this.margin, this.radius});

  final BorderRadius? radius;

  final List<QuotePlainRow> rows;
  final EdgeInsets? margin;

  Widget _tile(QuotePlainRow r) {
    final tile = Padding(
      padding: DS.sym(h: 14, v: 10),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: DS.s(44)),
        child: Row(children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(r.title, style: QuoteText.head),
                if (r.sub != null)
                  Padding(
                    padding: EdgeInsets.only(top: DS.gv(3)),
                    child: Text(r.sub!, style: QuoteText.small),
                  ),
              ],
            ),
          ),
          if (r.trailing != null) ...[Gap.h(8), r.trailing!],
        ]),
      ),
    );
    if (r.onTap == null) return tile;
    return InkWell(onTap: r.onTap, child: Semantics(container: true, label: r.semantics, child: tile));
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: margin ?? DS.insets(l: 18, t: 14, r: 18),
      child: DecoratedBox(
        decoration: BoxDecoration(color: Colors.white, borderRadius: radius ?? DS.br(CardRadius.tile), boxShadow: DS.shadows(Ink3D.softShadow)),
        child: ClipRRect(
          borderRadius: radius ?? DS.br(CardRadius.tile),
          child: Column(children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: StayLook.rowLine),
              _tile(rows[i]),
            ],
          ]),
        ),
      ),
    );
  }
}

// Empty or error message card, no art.
class QuoteMessageCard extends StatelessWidget {
  const QuoteMessageCard({super.key, required this.title, this.message, this.actionLabel, this.onAction, this.radius});

  final BorderRadius? radius;

  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.insets(l: 18, t: 20, r: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(color: Colors.white, borderRadius: radius ?? StayLook.cardRadius(68), boxShadow: DS.shadows(Ink3D.softShadow)),
          child: Padding(
            padding: DS.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: QuoteText.head)),
                if (message != null)
                  Padding(
                    padding: EdgeInsets.only(top: DS.gv(6)),
                    child: Text(message!, textAlign: TextAlign.center, style: QuoteText.small),
                  ),
                if (actionLabel != null && onAction != null)
                  Padding(
                    padding: EdgeInsets.only(top: DS.gv(12)),
                    child: Center(child: StayPill(label: actionLabel!, kind: StayPillKind.outline, onTap: onAction)),
                  ),
              ],
            ),
          ),
        ),
      );
}
