import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../outings/feed/feed_card.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/models/outing_models.dart';
import '../../outings/outing_strings.dart';
import '../widgets/rail_chevron.dart';

String _semanticsOf(Outing o) =>
    '${OutingStrings.wordCap(o.kind)}. ${o.title}. ${FeedCard.placeOf(o)}. ${OutingFormat.when(o.when)}. ${OutingFormat.goingLine(o)}';

/// Home Trending card: drawn mountain scene (a plan has no cover photo) with a glass panel; only "N going", no faces.
class TrendingPlanCard extends StatelessWidget {
  const TrendingPlanCard({super.key, required this.outing, required this.width, required this.minHeight, required this.onTap});

  final Outing outing;
  final double width;
  final double minHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final palette = MountainPalette.of(o.tripId);
    final radius = DS.circular(28);
    final ink = ListingTone.indigo.text;
    return SizedBox(
      width: width,
      child: RepaintBoundary(
        child: Tap3D(
          onTap: onTap,
          label: _semanticsOf(o),
          exclude: true,
          child: DecoratedBox(
            decoration: BoxDecoration(borderRadius: radius, boxShadow: ApprovedShadows.coloured(palette.near)),
            child: ClipRRect(
              borderRadius: radius,
              child: Stack(
                children: [
                  Positioned.fill(child: MountainScene(palette: palette)),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minHeight, minWidth: width),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          margin: DS.insets(l: 12, t: 12),
                          padding: DS.sym(h: 10, v: 3),
                          decoration: BoxDecoration(color: Ink3D.title.withValues(alpha: Alpha.v55), borderRadius: DS.circular(12)),
                          child: Text(OutingStrings.wordCap(o.kind), style: Ink3D.text(11, FontWeight.w700, Colors.white, letterSpacing: 0)),
                        ),
                        Padding(
                          padding: DS.insets(l: 9, t: 40, r: 9, b: 9),
                          child: Container(
                            width: double.infinity,
                            padding: DS.sym(h: 12, v: 9),
                            decoration: BoxDecoration(color: ExploreLook.glass, borderRadius: DS.circular(18)),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.titleStyle),
                                Text('${FeedCard.placeOf(o)} · ${OutingFormat.when(o.when)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: FeedCardFrame.lineStyle),
                                Gap.v(8),
                                Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: DS.gh(8),
                                  runSpacing: DS.gv(6),
                                  children: [
                                    Text(OutingStrings.going(o.goingCount), style: FeedCardFrame.chipStyle(Ink3D.title)),
                                    Container(
                                      padding: DS.sym(h: 10, v: 3),
                                      decoration: BoxDecoration(color: ListingTone.indigo.tint, borderRadius: DS.circular(12)),
                                      child: Text(OutingStrings.seatsLeft(o.kind, o.seatsLeft < 0 ? 0 : o.seatsLeft), style: FeedCardFrame.chipStyle(ink)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Home Upcoming ticket: date stub (none for a rough window), name, place and time, going line, kind tag.
class UpcomingTicket extends StatelessWidget {
  const UpcomingTicket({super.key, required this.outing, required this.onTap});

  final Outing outing;
  final VoidCallback onTap;

  static const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

  static String lineOf(Outing o) {
    final w = o.when;
    return '${FeedCard.placeOf(o)} · ${w is OutingAt ? OutingFormat.time(w.eventAt) : OutingFormat.when(w)}';
  }

  @override
  Widget build(BuildContext context) {
    final o = outing;
    final start = OutingFormat.startOf(o.when);
    final color = o.isEvent ? ExploreLook.eventTag : ExploreLook.planTag;
    return Tap3D(
      onTap: onTap,
      label: _semanticsOf(o),
      exclude: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: DS.insets(l: 12, r: 12, b: 12).copyWith(top: MediaQuery.textScalerOf(context).scale(DS.f(11)) * 1.6 + DS.s(4)),
            decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(20), boxShadow: ApprovedShadows.white),
            child: Row(
              children: [
                if (start != null) ...[
                  CustomPaint(
                    foregroundPainter: const _TearLinePainter(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: DS.s(52)),
                      child: Padding(
                        padding: DS.insets(r: 10, t: 2, b: 2),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('${start.day}', style: FeedCardFrame.titleStyle.copyWith(color: color)),
                            Text(_months[start.month - 1], style: FeedCardFrame.chipStyle(color)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Gap.h(13),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.titleStyle),
                      Text(lineOf(o), maxLines: 1, overflow: TextOverflow.ellipsis, style: FeedCardFrame.lineStyle),
                      Gap.v(3),
                      Text(OutingFormat.goingLine(o), maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.chipStyle(ListingTone.indigo.text)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: DS.s(11),
            top: -DS.s(6),
            child: Container(
              padding: DS.sym(h: 9, v: 2),
              decoration: BoxDecoration(color: color, borderRadius: DS.circular(10)),
              child: Text(OutingStrings.wordCap(o.kind), style: FeedCardFrame.chipStyle(Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}

class _TearLinePainter extends CustomPainter {
  const _TearLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ExploreLook.tearLine
      ..strokeWidth = 2;
    for (var y = 0.0; y < size.height; y += 7) {
      canvas.drawLine(Offset(size.width - 1, y), Offset(size.width - 1, y + 4 > size.height ? size.height : y + 4), paint);
    }
  }

  @override
  bool shouldRepaint(_TearLinePainter old) => false;
}
