import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/extra/ext_trip_replies.dart';

const double _primaryFont = 14.5;

/// The white owner enquiry card of mock own2b.
class StayEnquiryPlainCard extends StatelessWidget {
  const StayEnquiryPlainCard({
    super.key,
    required this.art,
    required this.status,
    required this.statusColor,
    required this.title,
    required this.summary,
    required this.cap,
    required this.number,
    this.unit,
    this.urgent = false,
    this.menuKey,
    this.onMenu,
    this.rows = const [],
    this.note,
    this.noteArt,
    this.primary,
    this.call,
    this.second,
    this.highlighted = false,
  });

  final String art;
  final String status;
  final Color statusColor;
  final String title;
  final String summary;
  final String? cap;
  final String? number;
  final String? unit;
  final bool urgent;
  final Key? menuKey;
  final VoidCallback? onMenu;
  final List<ReplyRow> rows;
  final String? note;
  final String? noteArt;
  final ReplyAction? primary;
  final ReplyAction? call;
  final ReplyAction? second;
  final bool highlighted;

  static const String urgentLabel = 'Urgent';

  Widget _head() => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Container(
              width: DS.s(48),
              height: DS.s(48),
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: DesignColors.brandTint, shape: BoxShape.circle),
              child: Image.asset(art, width: DS.s(34), height: DS.s(34), fit: BoxFit.contain),
            ),
          ),
          Gap.h(12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0)),
                Gap.v(4),
                Wrap(
                  spacing: DS.gh(10),
                  children: [
                    Text(status, style: Ink3D.text(12.5, FontWeight.w700, statusColor, letterSpacing: 0)),
                    if (urgent) Text(urgentLabel, style: Ink3D.text(12.5, FontWeight.w700, Form3D.errorText, letterSpacing: 0)),
                  ],
                ),
              ],
            ),
          ),
          if (onMenu != null)
            Tooltip(
              message: 'More',
              child: Tap3D(
                onTap: onMenu,
                tapKey: menuKey,
                label: 'More',
                child: SizedBox(width: DS.s(44), height: DS.s(44), child: Icon(Icons.more_vert_rounded, size: DS.s(22), color: DesignColors.brandNavy)),
              ),
            ),
        ],
      );

  Widget _price() => Container(
        width: double.infinity,
        margin: DS.gapInsets(t: 10),
        padding: DS.sym(h: 14, v: 10),
        decoration: BoxDecoration(color: DesignColors.brandTint, borderRadius: DS.circular(18)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cap != null) Text(cap!, style: Ink3D.text(12, FontWeight.w500, Ink3D.sub, letterSpacing: 0)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(number!, style: Ink3D.text(26, FontWeight.w700, DesignColors.brandNavy, height: 1.2, letterSpacing: 0)),
                  if (unit != null) ...[Gap.h(8), Text(unit!, style: Ink3D.text(12, FontWeight.w500, Ink3D.sub, letterSpacing: 0))],
                ],
              ),
            ),
          ],
        ),
      );

  Widget _row(ReplyRow r) => Container(
        padding: DS.sym(h: 2, v: 10),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Ink3D.line))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(r.label, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0))),
            Gap.h(10),
            Flexible(child: Text(r.value, textAlign: TextAlign.right, style: Ink3D.text(13, FontWeight.w700, Ink3D.title, letterSpacing: 0))),
          ],
        ),
      );

  Widget _primary(ReplyAction p) {
    final button = GradientPillButton(
      tone: ListingTone.indigo,
      label: p.label,
      height: 52,
      fontSize: _primaryFont,
      loading: p.busy,
      onTap: p.onTap,
      offColor: DesignColors.progressTrack,
      offLabelColor: Ink3D.grey,
    );
    return p.itemKey == null ? button : KeyedSubtree(key: p.itemKey, child: button);
  }

  Widget _outline(ReplyAction a, {bool danger = false}) {
    final live = a.onTap != null;
    return Tap3D(
      onTap: a.onTap,
      tapKey: a.itemKey,
      label: a.label,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(52)),
        alignment: Alignment.center,
        padding: DS.sym(h: 10, v: 6),
        decoration: BoxDecoration(
          color: live ? DesignColors.surface : DesignColors.progressTrack,
          borderRadius: DS.circular(26),
          border: Border.all(color: !live ? DesignColors.progressTrack : (danger ? DesignColors.dangerLine : DesignColors.brandRoyal), width: DS.s(1.5)),
        ),
        child: Text(
          a.label,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: Ink3D.text(13.5, FontWeight.w700, !live ? Ink3D.grey : (danger ? Form3D.errorText : DesignColors.brandNavy), letterSpacing: 0),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = note;
    final p = primary;
    final c = call;
    final s = second;
    return PlainCard(
      padding: DS.all(16),
      border: highlighted ? DesignColors.brandRoyal : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(),
          if (summary.isNotEmpty)
            Padding(
              padding: DS.gapInsets(t: 8),
              child: Text(summary, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, height: 1.45, letterSpacing: 0)),
            ),
          if (number != null && number!.isNotEmpty) _price(),
          for (final r in rows) _row(r),
          if (n != null)
            Padding(
              padding: DS.gapInsets(t: 10),
              child: Row(
                children: [
                  if (noteArt != null) ...[Image.asset(noteArt!, width: DS.s(20), height: DS.s(20), fit: BoxFit.contain), Gap.h(8)],
                  Expanded(child: Text(n, style: Ink3D.text(12.5, FontWeight.w600, RepliesLook.warnInk, height: 1.4, letterSpacing: 0))),
                ],
              ),
            ),
          if (p != null) ...[Gap.v(12), _primary(p)],
          if (c != null || s != null) ...[
            Gap.v(10),
            Row(
              children: [
                if (c != null) Expanded(child: _outline(c)),
                if (c != null && s != null) Gap.h(10),
                if (s != null) Expanded(child: _outline(s, danger: true)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Loading placeholder shaped like the card.
class StayEnquiryCardSkeleton extends StatelessWidget {
  const StayEnquiryCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: PlainCard(
          padding: DS.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SkeletonBox(height: DS.s(48), radius: DS.s(18)),
              Gap.v(10),
              SkeletonBox(height: DS.s(66), radius: DS.s(18)),
              Gap.v(10),
              SkeletonBox(height: DS.s(52), radius: DS.s(26)),
            ],
          ),
        ),
      );
}
