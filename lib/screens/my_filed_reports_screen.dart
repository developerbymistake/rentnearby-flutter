import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_jobs.dart' show JobsStateBlock;
import 'package:bakhli/design/extra/ext_reports.dart';
import '../config/app_insets.dart';
import '../config/app_routes.dart';
import '../controllers/report_controller.dart';
import '../models/listing_report_model.dart';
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
    return Scaffold(
      backgroundColor: Report3D.indigoPage,
      body: KitStatusBar(
        lightIcons: false,
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader3D(tone: tone, title: 'My Reports', subtitle: 'Listings you have reported', onBack: () => Get.back()),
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
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ListingTone tone) {
    return _reports.isEmpty
        ? LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + AppInsets.bottomViewPadding(context)),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: (box.maxHeight - DS.s(200)).clamp(DS.s(300), DS.s(540))),
                child: Center(child: JobsStateBlock(tone: tone, art: ListingArt.clipboard, title: "You haven't reported any listings")),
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
                  report: r,
                  onTap: () => Get.toNamed(AppRoutes.reportDetail, arguments: r),
                ),
              );
            },
          );
  }

  Widget _buildShimmer() => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [for (var i = 0; i < 4; i++) const ReportRowSkeleton()],
      );
}
