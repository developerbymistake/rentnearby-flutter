import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_jobs.dart' show JobsStateBlock;
import 'package:bakhli/design/extra/ext_reports.dart';
import '../config/app_insets.dart';
import '../config/app_routes.dart';
import '../controllers/report_controller.dart';
import '../models/listing_report_model.dart';
import '../utils/report_audience.dart';
import '../widgets/report_row.dart';

class MyFiledReportsScreen extends StatefulWidget {
  const MyFiledReportsScreen({super.key});
  @override
  State<MyFiledReportsScreen> createState() => _MyFiledReportsScreenState();
}

class _MyFiledReportsScreenState extends State<MyFiledReportsScreen> {
  final _reportCtrl = Get.find<ReportController>();
  List<ListingReportModel> _reports = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reportCtrl.fetchMyFiledReports().then((r) {
      if (mounted) setState(() { _reports = r; _loading = false; });
    });
  }

  @override
  Widget build(BuildContext context) {
    final tone = ListingTone.indigo;
    if (ReportAudience.owner) return _ownerPage(context, tone);
    return Scaffold(
      backgroundColor: Report3D.indigoPage,
      body: Column(
        children: [
          PlainHeader(title: 'My Reports', subtitle: 'Listings you have reported', onBack: () => Get.back()),
          ToastSlot(margin: EdgeInsets.fromLTRB(DS.s(16), DS.gv(10), DS.s(16), 0)),
          Expanded(
            child: KitSwitcher(
              child: _loading
                  ? KeyedSubtree(key: const ValueKey('kit_skeleton'), child: _buildShimmer())
                  : KeyedSubtree(key: const ValueKey('kit_content'), child: _content(context, tone)),
            ),
          ),
        ],
      ),
    );
  }

  // Owners keep the earlier look.
  Widget _ownerPage(BuildContext context, ListingTone tone) {
    return Scaffold(
      backgroundColor: Report3D.indigoPage,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ReportHeader3D(tone: tone, title: 'My Reports', subtitle: 'Listings you have reported', onBack: () => Get.back()),
            ToastSlot(margin: EdgeInsets.fromLTRB(DS.s(16), DS.gv(10), DS.s(16), 0)),
            Expanded(
              child: KitSwitcher(
                child: _loading
                    ? KeyedSubtree(key: const ValueKey('kit_skeleton'), child: _buildShimmer(owner: true))
                    : KeyedSubtree(key: const ValueKey('kit_content'), child: _content(context, tone, owner: true)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ListingTone tone, {bool owner = false}) {
    return _reports.isEmpty
        ? LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + AppInsets.bottomViewPadding(context)),
              child: owner
                  ? StateCard3D(
                      tone: tone,
                      art: ListingArt.clipboard,
                      title: "You haven't reported any listings",
                      layout: StateLayout.tall,
                      artInside: true,
                      minHeight: (box.maxHeight - DS.s(200)).clamp(DS.s(300), DS.s(540)),
                    )
                  : ConstrainedBox(
                      constraints: BoxConstraints(minHeight: (box.maxHeight - DS.s(200)).clamp(DS.s(300), DS.s(540))),
                      child: Center(
                        child: JobsStateBlock(tone: tone, art: ListingArt.clipboard, title: "You haven't reported any listings"),
                      ),
                    ),
            ),
          )
        : ListView.builder(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + AppInsets.bottomViewPadding(context)),
            itemCount: _reports.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) return ReportCountLabel(_reports.length == 1 ? '1 REPORT' : '${_reports.length} REPORTS');
              final r = _reports[i - 1];
              return EntranceOnce(
                key: ValueKey(r.id),
                index: i - 1,
                child: ReportRow(
                  plain: !owner,
                  report: r,
                  onTap: () => Get.toNamed(AppRoutes.reportDetail, arguments: r),
                ),
              );
            },
          );
  }

  Widget _buildShimmer({bool owner = false}) => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: owner ? null : EdgeInsets.zero,
        children: [
          const ReportCountLabel(' '),
          for (var i = 0; i < 4; i++)
            if (owner) const ReportCardSkeleton() else PlainCard(child: SkeletonBox(height: DS.s(92), radius: DS.radius(14))),
        ],
      );
}
