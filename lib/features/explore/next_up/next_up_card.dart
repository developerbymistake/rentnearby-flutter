import 'package:flutter/material.dart';

import '../../../design/design.dart';
import 'next_up_models.dart';
import 'next_up_rows.dart';

/// The coral card of mock #triprem: header (title, dates, badge, chevron) and one row per open thing. Content sized.
class NextUpCard extends StatelessWidget {
  const NextUpCard({
    super.key,
    required this.item,
    required this.rows,
    required this.onOpen,
    required this.onRow,
    this.oneLineTitle = false,
  });

  final NextUpItem item;
  final List<NextUpRow> rows;
  final VoidCallback onOpen;
  final ValueChanged<NextUpRow> onRow;

  /// Sideways cards keep the title on one line (mock box D).
  final bool oneLineTitle;

  static Key cardKey(String tripId) => ValueKey('next_up_card_$tripId');

  static Key pillKey(String tripId, NextUpRowKind kind) => ValueKey('next_up_pill_${tripId}_${kind.name}');

  static const ListingPalette _coral = ListingPalette.coral;
  static const double _radius = 24;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: cardKey(item.tripId),
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: DS.circular(_radius),
          boxShadow: DS.shadows([
            BoxShadow(color: _coral.g2.withValues(alpha: Alpha.v18), offset: const Offset(0, 5)),
            BoxShadow(color: _coral.g2.withValues(alpha: Alpha.soft), offset: const Offset(0, 10), blurRadius: 22),
          ]),
        ),
        child: ClipRRect(
          borderRadius: DS.circular(_radius),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _header(),
              for (var i = 0; i < rows.length; i++) _row(rows[i], first: i == 0, last: i == rows.length - 1),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    final badge = NextUpRules.badge(item);
    final sub = NextUpRules.sub(item);
    return Semantics(
      button: true,
      container: true,
      onTap: onOpen,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: _coral.gradient),
        child: Stack(
          children: [
            _bubble(116, Alpha.v14, right: -26, top: -46),
            _bubble(64, Alpha.v10, right: 52, bottom: -38),
            Padding(
              padding: DS.insets(l: 18, t: 16, r: 12, b: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.title,
                          maxLines: oneLineTitle ? 1 : null,
                          overflow: oneLineTitle ? TextOverflow.ellipsis : null,
                          style: Ink3D.text(18, FontWeight.w700, Colors.white, letterSpacing: 0),
                        ),
                        if (sub.isNotEmpty) Text(sub, style: Ink3D.text(12.5, FontWeight.w400, _coral.tint, letterSpacing: 0)),
                      ],
                    ),
                  ),
                  if (badge.isNotEmpty) ...[
                    Gap.h(8),
                    Container(
                      padding: DS.sym(h: 12, v: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: DS.circular(16),
                        boxShadow: DS.shadows([BoxShadow(color: _coral.text.withValues(alpha: Alpha.v22), offset: const Offset(0, 3))]),
                      ),
                      child: Text(badge, style: Ink3D.text(13, FontWeight.w700, _coral.text, letterSpacing: 0)),
                    ),
                  ],
                  Gap.h(6),
                  Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Colors.white),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble(double size, double alpha, {required double right, double? top, double? bottom}) => Positioned(
        right: DS.s(right),
        top: top == null ? null : DS.s(top),
        bottom: bottom == null ? null : DS.s(bottom),
        child: Container(
          width: DS.s(size),
          height: DS.s(size),
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
        ),
      );

  Widget _row(NextUpRow r, {required bool first, required bool last}) => Padding(
        padding: DS.insets(l: 14, r: 14, t: first ? 3 : 0, b: last ? 4 : 0),
        child: DecoratedBox(
          decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: _coral.page))),
          child: Padding(
            padding: DS.sym(h: 2, v: 9),
            child: Row(
              children: [
                Container(
                  width: DS.s(50),
                  height: DS.s(50),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: _coral.tint, borderRadius: DS.circular(16)),
                  child: ExcludeSemantics(child: Image.asset(r.art, width: DS.s(38), height: DS.s(38), fit: BoxFit.contain)),
                ),
                Gap.h(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(r.title, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
                      Text(r.line, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
                    ],
                  ),
                ),
                Gap.h(8),
                _pill(r),
              ],
            ),
          ),
        ),
      );

  Widget _pill(NextUpRow r) => Semantics(
        button: true,
        container: true,
        label: '${r.pill}, ${r.title}',
        onTap: () => onRow(r),
        excludeSemantics: true,
        child: Tap3D(
          tapKey: pillKey(item.tripId, r.kind),
          onTap: () => onRow(r),
          child: Padding(
            padding: DS.sym(v: 5),
            child: Container(
              constraints: BoxConstraints(minHeight: DS.s(ControlSizes.smallPill), minWidth: DS.s(62)),
              padding: DS.sym(h: 14, v: 7),
              decoration: BoxDecoration(
                color: r.done ? ListingPalette.forest.page : _coral.page,
                borderRadius: DS.circular(18),
                boxShadow: r.done ? null : DS.shadows([BoxShadow(color: _coral.button, offset: const Offset(0, 3))]),
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(r.pill, maxLines: 1, style: Ink3D.text(13, FontWeight.w700, r.done ? ListingPalette.forest.g2 : _coral.text, letterSpacing: 0)),
              ),
            ),
          ),
        ),
      );
}
