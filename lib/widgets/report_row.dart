import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_reports.dart';
import '../models/listing_report_model.dart';
import '../utils/app_date_format.dart';
import '../utils/listing_kind_visuals.dart';

class ReportRow extends StatelessWidget {
  final ListingReportModel report;
  final bool showKind;
  final VoidCallback onTap;

  const ReportRow({super.key, required this.report, required this.onTap, this.showKind = true});

  static String iconOf(String listingType) => listingType == 'Job' ? ListingArt.briefcase : Report3D.art(listingType);

  @override
  Widget build(BuildContext context) => _plainCard(report);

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
                ReportStatusPill(status: r.status, plain: true),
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

/// Loading rows of the report lists: a round dot and two lines on a white card.
class ReportRowSkeleton extends StatelessWidget {
  const ReportRowSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: PlainCard(
          padding: DS.all(16),
          child: Row(
            children: [
              SkeletonBox(width: DS.s(48), height: DS.s(48), radius: DS.radius(24)),
              Gap.h(14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FractionallySizedBox(widthFactor: 0.7, child: SkeletonBox(height: DS.s(12), radius: DS.radius(6))),
                    Gap.v(10),
                    FractionallySizedBox(widthFactor: 0.4, child: SkeletonBox(height: DS.s(12), radius: DS.radius(6))),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}
