import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_jobs.dart' show JobsStateBlock;
import 'package:bakhli/design/extra/ext_reports.dart';
import '../config/app_insets.dart';
import '../config/app_routes.dart';
import '../config/paging_strings.dart';
import '../controllers/report_controller.dart';
import '../models/listing_report_model.dart';
import '../utils/paged_list_controller.dart';
import '../widgets/paged_footer.dart';
import '../widgets/report_row.dart';

class ListingReportsScreen extends StatefulWidget {
  const ListingReportsScreen({super.key});
  @override
  State<ListingReportsScreen> createState() => _ListingReportsScreenState();
}

class _ListingReportsScreenState extends State<ListingReportsScreen> {
  final _reportCtrl = Get.find<ReportController>();
  late final String _listingId;
  late final String _listingType;
  late final String _title;
  late final PagedListController<ListingReportModel> _pages = PagedListController(
    fetch: (cursor, {force = false}) => _reportCtrl.listingReportsPage(_listingId, _listingType, cursor: cursor),
    idOf: (r) => r.id,
  );

  @override
  void initState() {
    super.initState();
    final args = Get.arguments as Map;
    _listingId = args['listingId'] as String;
    _listingType = args['listingType'] as String;
    _title = args['title'] as String;
    _pages.load();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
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
              PageHeader3D(tone: tone, title: 'Reports on $_title', subtitle: 'Reason, status and filed date only', inlineTitle: true, onBack: () => Get.back()),
              Gap.v(8),
              ToastSlot(margin: EdgeInsets.fromLTRB(DS.s(16), DS.gv(10), DS.s(16), 0)),
              Expanded(
                child: Obx(() {
                  final state = _pages.state.value;
                  return KitSwitcher(
                    child: state == PagedState.idle || state == PagedState.loading
                        ? KeyedSubtree(key: const ValueKey('kit_skeleton'), child: _buildShimmer())
                        : KeyedSubtree(key: const ValueKey('kit_content'), child: _content(context, tone)),
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, ListingTone tone) {
    return Obx(() {
      final state = _pages.state.value;
      if (state == PagedState.failed || state == PagedState.offline) {
        return Center(child: TextLink(label: PagingStrings.loadMoreFailed, onTap: _pages.load));
      }
      return _list(context, tone, _pages.items.toList());
    });
  }

  Widget _list(BuildContext context, ListingTone tone, List<ListingReportModel> reports) {
    return reports.isEmpty && !_pages.hasMore
        ? LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + AppInsets.bottomViewPadding(context)),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: (box.maxHeight - DS.s(200)).clamp(DS.s(300), DS.s(540))),
                child: Center(child: JobsStateBlock(tone: tone, art: ListingArt.clipboard, title: 'No reports found')),
              ),
            ),
          )
        : PagedScrollTrigger(
            controller: _pages,
            child: ListView.builder(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.only(bottom: DS.s(KitMetrics.gutter) + AppInsets.bottomViewPadding(context)),
              itemCount: reports.length + 2,
              itemBuilder: (_, i) {
                // No total is claimed while there are more pages.
                if (i == 0) return ReportCountLabel(reports.length == 1 && !_pages.hasMore ? '1 REPORT' : '${reports.length}${_pages.hasMore ? '+' : ''} REPORTS');
                if (i > reports.length) return PagedFooter(controller: _pages);
                final r = reports[i - 1];
                return EntranceOnce(
                  key: ValueKey(r.id),
                  index: (i - 1) % 20,
                  child: ReportRow(
                    report: r,
                    showKind: false,
                    onTap: () => Get.toNamed(AppRoutes.reportDetail, arguments: r),
                  ),
                );
              },
            ),
          );
  }

  Widget _buildShimmer() => ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [for (var i = 0; i < 4; i++) const ReportRowSkeleton()],
      );
}
