import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/chat_kit.dart';
import 'package:bakhli/design/extra/ext_reports.dart';
import '../models/listing_report_model.dart';
import '../utils/app_date_format.dart';
import '../utils/listing_kind_visuals.dart';

class ReportRow extends StatelessWidget {
  final ListingReportModel report;
  final bool showKind;
  final VoidCallback onTap;
  final bool plain;

  const ReportRow({super.key, required this.report, required this.onTap, this.showKind = true, this.plain = false});

  static KitTone toneOf(String listingType) {
    final kind = ChatKindStyle.of(listingType);
    return KitTone(
      accent: kind.accent,
      accentDark: kind.dark,
      tint: kind.tint,
      gradient: kind.gradient,
      glow: kind.dark,
    );
  }

  static String iconOf(String listingType) => Report3D.art(listingType);

  @override
  Widget build(BuildContext context) {
    final r = report;
    if (plain) return _plainCard(r);
    return ReportCard3D(
      tone: Report3D.tone(r.listingType),
      art: iconOf(r.listingType),
      eyebrow: showKind ? '${ListingKindVisuals.labelOf(r.listingType)} REPORT' : null,
      title: r.reasonName,
      subtitle: 'Filed ${AppDateFormat.date(r.createdAt)}',
      status: r.status,
      onTap: onTap,
    );
  }

  Widget _plainCard(ListingReportModel r) {
    final tone = ListingTone.indigo;
    return PlainCard(
      onTap: onTap,
      padding: DS.all(16),
      child: Row(
        children: [
          ExcludeSemantics(child: Art3D(asset: iconOf(r.listingType), size: 56, shadowBlur: 3, shadowOffset: const Offset(2, 4), shadowAlpha: 0.25)),
          Gap.h(14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showKind)
                  Text('${ListingKindVisuals.labelOf(r.listingType)} REPORT', style: Ink3D.text(11, FontWeight.w700, tone.g2, letterSpacing: 0.6)),
                Gap.v(2),
                Text(r.reasonName, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0)),
                Gap.v(2),
                Text('Filed ${AppDateFormat.date(r.createdAt)}', style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                Gap.v(8),
                Container(
                  padding: DS.sym(h: 10, v: 3),
                  decoration: BoxDecoration(color: DesignColors.tint(Report3D.statusDot(r.status), Alpha.soft), borderRadius: DS.circular(14)),
                  child: ReportStatusPill(status: r.status, plain: true),
                ),
              ],
            ),
          ),
          Gap.h(10),
          Container(
            width: DS.s(42),
            height: DS.s(42),
            decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.goBtn)),
            child: Icon(Icons.arrow_forward_rounded, size: DS.s(22), color: tone.text),
          ),
        ],
      ),
    );
  }
}
