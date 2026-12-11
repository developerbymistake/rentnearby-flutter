import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../buddy/shared/widgets/buddy_avatar.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_strings.dart';
import '../../trip/widgets/hub/hub_tokens.dart';
import 'next_up_models.dart';
import 'next_up_rows.dart';
import 'next_up_strings.dart';

class NextUpCard extends StatelessWidget {
  const NextUpCard({
    super.key,
    required this.item,
    required this.rows,
    required this.onOpen,
    required this.onRow,
    required this.folded,
    required this.onFold,
  });

  final NextUpItem item;
  final List<NextUpRow> rows;
  final VoidCallback onOpen;
  final ValueChanged<NextUpRow> onRow;

  final bool folded;
  final VoidCallback onFold;

  static Key cardKey(String tripId) => ValueKey('next_up_card_$tripId');

  static Key pillKey(String tripId, NextUpRowKind kind) => ValueKey('next_up_pill_${tripId}_${kind.name}');

  static Key foldKey(String tripId) => ValueKey('next_up_fold_$tripId');

  Widget _tag(OutingVisibility visibility) => Container(
        constraints: BoxConstraints(minHeight: DS.s(24)),
        padding: DS.sym(h: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(12)),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(OutingStrings.visibilityTag(visibility), maxLines: 1, style: Ink3D.text(11.5, FontWeight.w700, HubTokens.gradientStart, letterSpacing: 0)),
        ),
      );

  static const BoxDecoration _headerFill = BoxDecoration(
    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [HubTokens.gradientStart, HubTokens.accent]),
  );

  Widget _going() => Row(
        children: [
          if (item.going.isNotEmpty) ...[BuddyAvatarStack(people: item.going, size: BuddyAvatarSize.sm), Gap.h(8)],
          Flexible(child: Text(NextUpStrings.going(item.goingCount), style: Ink3D.text(12, FontWeight.w400, HubTokens.grey, height: 1.5, letterSpacing: 0))),
        ],
      );

  bool get _tracked => item.isOwner && item.phase == NextUpPhase.upcoming;

  String get _when => [NextUpRules.badge(item), NextUpRules.sub(item)].where((s) => s.isNotEmpty).join(' · ');

  String _stripTitle(NextUpRow r) => switch (r.kind) {
        NextUpRowKind.stay => NextUpStrings.stayIn(item.cityName),
        NextUpRowKind.taxi => NextUpStrings.localTaxi,
        NextUpRowKind.expenses => r.line,
        _ => r.title,
      };

  @override
  Widget build(BuildContext context) {
    final steps = _tracked ? rows.where((r) => r.kind == NextUpRowKind.stay || r.kind == NextUpRowKind.taxi).toList() : <NextUpRow>[];
    final done = steps.where((r) => r.done).length;
    final percent = steps.isEmpty ? null : (done * 100 / steps.length).round();
    final next = NextUpRules.isSmall(item) ? null : rows.where((r) => !r.done).firstOrNull;
    final radius = folded ? DS.br(CardRadius.card) : HubTokens.cardRadius(68);
    return GestureDetector(
      key: cardKey(item.tripId),
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: radius, boxShadow: HubTokens.cardShadow),
        child: ClipRRect(
          borderRadius: radius,
          child: Material(type: MaterialType.transparency, child: folded ? _folded(percent, next) : _open(steps.length, done, percent ?? 0, next)),
        ),
      ),
    );
  }

  Widget _caret() => Semantics(
        button: true,
        container: true,
        label: folded ? NextUpStrings.unfold : NextUpStrings.fold,
        onTap: onFold,
        child: GestureDetector(
          key: foldKey(item.tripId),
          behavior: HitTestBehavior.opaque,
          onTap: onFold,
          child: SizedBox.square(
            dimension: kMinInteractiveDimension,
            child: Center(
              child: Container(
                width: DS.s(34),
                height: DS.s(34),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                child: RotatedBox(
                  quarterTurns: folded ? 0 : 2,
                  child: Center(child: CustomPaint(size: Size(DS.s(9), DS.s(5)), painter: const _CaretPainter())),
                ),
              ),
            ),
          ),
        ),
      );

  double get _caretRoom => DS.s(46);

  double get _caretSpill => (kMinInteractiveDimension - _caretRoom) / 2;

  Widget _folded(int? percent, NextUpRow? next) => Stack(
        children: [
          _foldedBody(percent, next),
          Positioned(top: 0, bottom: 0, right: DS.s(8) - _caretSpill, child: Center(child: _caret())),
        ],
      );

  Widget _foldedBody(int? percent, NextUpRow? next) => Container(
        decoration: _headerFill,
        padding: DS.insets(l: 14, t: 12, r: 8, b: 12),
        child: Row(
          children: [
            if (percent != null) ...[
              Container(
                padding: EdgeInsets.all(DS.s(3)),
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                child: _SweepRing(percent: percent, size: 46, thickness: 5, center: Text('$percent%', style: Ink3D.text(12, FontWeight.w700, HubTokens.ink, letterSpacing: 0))),
              ),
              Gap.h(12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Colors.white, letterSpacing: 0))),
                      if (item.visibility != null) ...[Gap.h(8), _tag(item.visibility!)],
                    ],
                  ),
                  Text(
                    [NextUpRules.badge(item), if (next != null) NextUpStrings.nextUp(_stripTitle(next))].where((s) => s.isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ink3D.text(12, FontWeight.w400, Colors.white.withValues(alpha: .92), letterSpacing: 0),
                  ),
                ],
              ),
            ),
            Gap.h(6),
            SizedBox.square(dimension: _caretRoom),
          ],
        ),
      );

  Widget _open(int total, int done, int percent, NextUpRow? next) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              Container(
                decoration: _headerFill,
                padding: DS.insets(l: 18, t: 10, r: 12, b: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        container: true,
                        onTap: onOpen,
                        child: Padding(
                          padding: DS.insets(t: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(child: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Colors.white, height: 1.5, letterSpacing: 0))),
                                  if (item.visibility != null) ...[Gap.h(8), _tag(item.visibility!)],
                                ],
                              ),
                              Text(_when, style: Ink3D.text(12, FontWeight.w400, Colors.white.withValues(alpha: .92), height: 1.5, letterSpacing: 0)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Gap.h(2),
                    SizedBox.square(dimension: _caretRoom),
                  ],
                ),
              ),
              Positioned(top: DS.s(10) - _caretSpill, right: DS.s(12) - _caretSpill, child: _caret()),
            ],
          ),
          Padding(
        padding: DS.insets(l: 18, t: 2, r: 18, b: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Gap.v(10),
            _going(),
            Gap.v(10),
            if (total > 0) ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Stat(icon: TravelIcon.note, value: NextUpStrings.stepsCount(done, total), label: NextUpStrings.stepsDone(total)),
                      Gap.v(12),
                      _Stat(icon: TravelIcon.bell, value: '${item.joinRequests}', label: NextUpStrings.needsYou),
                      Gap.v(12),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(right: DS.s(2)),
                  child: _SweepRing(
                    percent: percent,
                    size: 104,
                    thickness: 11,
                    center: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$percent%', style: Ink3D.text(24, FontWeight.w700, HubTokens.ink, height: 1, letterSpacing: 0)),
                        Text(NextUpStrings.ready, style: Ink3D.text(11, FontWeight.w400, HubTokens.grey, height: 21 / 11, letterSpacing: 0)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            ],
            if (rows.isNotEmpty)
            Container(
              margin: EdgeInsets.only(top: DS.gv(6)),
              padding: EdgeInsets.only(top: DS.s(12)),
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: HubTokens.line))),
              child: Column(
                children: [
                  for (var at = 0; at < rows.length; at += _perLine)
                    Padding(
                      padding: at == 0 ? EdgeInsets.zero : EdgeInsets.only(top: DS.s(12)),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = at; i < at + _perLine && i < rows.length; i++) ...[if (i > at) Gap.h(10), Expanded(child: _column(rows[i]))],
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (next != null) _Strip(title: _stripTitle(next), onTap: () => onRow(next)),
          ],
        ),
      ),
        ],
      );

  int get _perLine => rows.length > 3 ? 2 : 3;

  Widget _column(NextUpRow r) {
    final (from, to) = switch (r.kind) {
      NextUpRowKind.stay => (const Color(0xFF66BB6A), const Color(0xFF2E7D32)),
      NextUpRowKind.taxi => (const Color(0xFFFA7D82), const Color(0xFFE0525C)),
      _ => (HubTokens.gradientStart, HubTokens.accent),
    };
    return Semantics(
      button: true,
      container: true,
      label: '${r.title}, ${r.line}, ${r.pill}',
      onTap: () => onRow(r),
      excludeSemantics: true,
      child: InkWell(
      key: pillKey(item.tripId, r.kind),
      onTap: () => onRow(r),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(11.5, FontWeight.w600, HubTokens.sub, height: 1.5, letterSpacing: 0)),
          if (_tracked && r.kind != NextUpRowKind.chat)
            Container(
            width: double.infinity,
            height: DS.s(6),
            margin: EdgeInsets.only(top: DS.gv(5), bottom: DS.gv(4)),
            decoration: BoxDecoration(color: HubTokens.trackBar, borderRadius: DS.circular(4)),
            child: r.done ? DecoratedBox(decoration: BoxDecoration(borderRadius: DS.circular(4), gradient: LinearGradient(colors: [from, to]))) : null,
          ),
          Text(r.line, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(11, FontWeight.w400, HubTokens.grey, height: 22 / 11, letterSpacing: 0)),
          Text('${r.pill} ›', maxLines: 1, style: Ink3D.text(13, FontWeight.w700, HubTokens.accent, letterSpacing: 0)),
        ],
      ),
      ),
    );
  }
}

class _CaretPainter extends CustomPainter {
  const _CaretPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = HubTokens.accent);
  }

  @override
  bool shouldRepaint(_CaretPainter old) => false;
}

class _Stat extends StatelessWidget {
  final String icon;
  final String value;
  final String label;
  const _Stat({required this.icon, required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: DS.s(34),
          height: DS.s(34),
          alignment: Alignment.center,
          decoration: const BoxDecoration(color: HubTokens.chipBg, shape: BoxShape.circle),
          child: Image.asset(icon, width: DS.s(22), height: DS.s(22)),
        ),
        Gap.h(10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: Ink3D.text(20, FontWeight.w700, HubTokens.ink, height: 1.05, letterSpacing: 0)),
              if (label.isNotEmpty)
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ink3D.text(12, FontWeight.w400, HubTokens.grey, height: 1.75, letterSpacing: 0),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Strip extends StatelessWidget {
  final String title;
  final VoidCallback onTap;
  const _Strip({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: DS.gv(14)),
      child: Semantics(
      button: true,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: DS.br(CardRadius.card),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [HubTokens.gradientStart, HubTokens.accent]),
          boxShadow: [BoxShadow(color: DesignColors.brandRoyal25, offset: Offset(0, DS.s(6)), blurRadius: DS.s(14))],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: DS.br(CardRadius.card),
            child: Padding(
              padding: DS.insets(l: 16, t: 13, r: 12, b: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          NextUpStrings.nextStep,
                          style: Ink3D.text(12, FontWeight.w400, Colors.white.withValues(alpha: .92), height: 1.5, letterSpacing: 0),
                        ),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Ink3D.text(17, FontWeight.w700, Colors.white, letterSpacing: 0),
                        ),
                      ],
                    ),
                  ),
                  Gap.h(10),
                  Container(
                    width: DS.s(38),
                    height: DS.s(38),
                    decoration: BoxDecoration(
                      color: Color(0xFFFAFAFA),
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: const Color(0x2E000000), offset: Offset(DS.s(3), DS.s(5)), blurRadius: DS.s(8))],
                    ),
                    alignment: Alignment.center,
                    child: Icon(Icons.arrow_forward_rounded, size: DS.s(20), color: HubTokens.accent),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

class _SweepRing extends StatelessWidget {
  const _SweepRing({required this.percent, required this.size, required this.thickness, required this.center});

  final int percent;
  final double size;
  final double thickness;
  final Widget center;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: DS.s(size),
        height: DS.s(size),
        child: CustomPaint(
          painter: _SweepPainter(percent.clamp(0, 100) / 100, DS.s(thickness)),
          child: Padding(padding: EdgeInsets.all(DS.s(thickness)), child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: center))),
        ),
      );
}

class _SweepPainter extends CustomPainter {
  _SweepPainter(this.fraction, this.thickness);

  final double fraction;
  final double thickness;

  static final List<Color> _colors = [
    ListingPalette.teal.g1,
    MealsGradient.cD.g1,
    MealsGradient.cC.g2,
    ListingPalette.sunrise.g2,
    ListingPalette.forest.g1,
    ListingPalette.teal.g1,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(thickness / 2);
    Paint ring(double alpha) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..shader = SweepGradient(
        colors: [for (final c in _colors) c.withValues(alpha: alpha)],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, 0, math.pi * 2, false, ring(.45));
    if (fraction > 0) canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction, false, ring(1));
  }

  @override
  bool shouldRepaint(_SweepPainter old) => old.fraction != fraction || old.thickness != thickness;
}
