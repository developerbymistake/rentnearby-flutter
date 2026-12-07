import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_reports.dart';
import '../config/app_insets.dart';
import '../models/listing_report_model.dart';
import '../utils/app_date_format.dart';
import '../utils/listing_kind_visuals.dart';
import '../widgets/report_row.dart';

class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final r = Get.arguments as ListingReportModel;
    final tone = ListingTone.indigo;
    final hasDetails = r.details.isNotEmpty;
    final resolved = r.resolvedAt;

    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      body: KitStatusBar(
        lightIcons: false,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader3D(tone: tone, title: 'Report Details', inlineTitle: true, onBack: () => Get.back()),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.only(bottom: DS.s(KitMetrics.sectionGap) + AppInsets.bottomViewPadding(context)),
                  child: StaggerColumn(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: DS.gapInsets(l: 22, t: 12, r: 22),
                        child: Row(
                          children: [
                            ExcludeSemantics(child: Art3D(asset: ReportRow.iconOf(r.listingType), size: 28, shadowBlur: 2, shadowOffset: const Offset(1, 2), shadowAlpha: 0.2)),
                            Gap.h(8),
                            Expanded(child: Text(ListingKindVisuals.labelOf(r.listingType), style: Ink3D.text(13, FontWeight.w700, tone.text, letterSpacing: 0.6))),
                          ],
                        ),
                      ),
                      _ReasonCard(reason: r.reasonName),
                      PlainCard(
                        padding: DS.sym(h: 18, v: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _Field(
                              label: 'Message from reporter',
                              first: true,
                              child: Text(
                                hasDetails ? r.details : 'No additional details provided.',
                                style: Ink3D.text(14.5, FontWeight.w400, hasDetails ? Ink3D.sub : Ink3D.hint, letterSpacing: 0, height: 1.5)
                                    .copyWith(fontStyle: hasDetails ? FontStyle.normal : FontStyle.italic),
                              ),
                            ),
                            _Field(label: 'Status', child: ReportStatusPill(status: r.status, plain: true)),
                            _Field(label: 'Filed on', child: _value(AppDateFormat.date(r.createdAt))),
                            if (resolved != null) _Field(label: 'Resolved on', child: _value(AppDateFormat.date(resolved))),
                          ],
                        ),
                      ),
                      ReportNote3D.privacy(tone: tone, text: "The reporter's identity is withheld to protect their privacy."),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _value(String text) => Text(text, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0));
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.first = false});

  final String label;
  final Widget child;
  final bool first;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(v: 12),
        decoration: BoxDecoration(border: first ? null : const Border(top: BorderSide(color: Ink3D.line))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
            Gap.v(4),
            child,
          ],
        ),
      );
}

class _ReasonCard extends StatelessWidget {
  const _ReasonCard({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    return PlainCard(
      padding: DS.all(16),
      child: Row(
        children: [
          const ExcludeSemantics(child: Art3D(asset: ListingArt.warning, size: 56, shadowBlur: 3, shadowOffset: Offset(2, 4), shadowAlpha: 0.25)),
          Gap.h(14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('REASON', style: Ink3D.text(11, FontWeight.w700, Ink3D.hint, letterSpacing: 0.6)),
                Gap.v(2),
                Text(reason, style: Ink3D.text(19, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
