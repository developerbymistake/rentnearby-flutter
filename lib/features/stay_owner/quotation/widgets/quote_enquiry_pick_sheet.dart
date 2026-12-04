import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/paging_strings.dart';
import '../../../../design/design.dart';
import '../../../../utils/keyset_page.dart';
import '../../../../utils/paged_list_controller.dart';
import '../../../../widgets/paged_footer.dart';
import '../../../../widgets/paged_in_scroll.dart';
import '../../../stay/enquiries/stay_enquiries_controller.dart';
import '../../../stay/enquiries/stay_enquiry_format.dart';
import '../../../trip/data/trip_enquiry_repository.dart';
import '../../../trip/models/trip_enquiry_model.dart';
import '../../../owner_core/ui/owner_ui.dart';
import '../../enquiries_tab/stay_work_format.dart';
import '../../strings/stay_quote_strings.dart';
import '../../strings/stay_work_strings.dart';
import '../model/quote_prefill.dart';
import 'quote_line_card.dart';
import 'quote_plain_rows.dart';

typedef QuoteEnquiryLoader = Future<List<TripEnquiryModel>> Function(String bucket);

typedef QuoteEnquiryPager = Future<KeysetPage<TripEnquiryModel>> Function(String bucket, String? cursor);

// "Choose an enquiry" (mock Q3 / Q4): buckets are read one after another; a failed one goes to the back once.
class QuoteEnquiryPickSheet extends StatefulWidget {
  const QuoteEnquiryPickSheet({super.key, this.enquiries, this.loader, this.pager});

  final List<TripEnquiryModel>? enquiries;

  final QuoteEnquiryLoader? loader;
  final QuoteEnquiryPager? pager;

  static const Set<String> open = {
    TripEnquiryStatuses.asked,
    TripEnquiryStatuses.countered,
    TripEnquiryStatuses.offered,
    TripEnquiryStatuses.confirmedByBoth,
    TripEnquiryStatuses.confirmedByTraveller,
  };

  static const List<String> buckets = [StayEnquiryBucket.newOnes, StayEnquiryBucket.offered, StayEnquiryBucket.confirmed];

  static Future<KeysetPage<TripEnquiryModel>> ownerPage(String bucket, String? cursor) async {
    final fetch = StayEnquiriesController.debugFetch;
    if (fetch == null) {
      final page = await const TripEnquiryRepository().ownerList(status: bucket, pageSize: StayEnquiriesController.pageSize, cursor: cursor, counts: false);
      return KeysetPage(items: page.items, nextCursor: page.nextCursor);
    }
    final res = await fetch(bucket, 1, StayEnquiriesController.pageSize);
    final data = res['data'];
    return KeysetPage(items: TripOwnerEnquiryPage.fromJson(data is Map<String, dynamic> ? data : const {}).items);
  }

  static bool isOpen(TripEnquiryModel e) => open.contains(e.status) && StayEnquiryBucket.of(e) != StayEnquiryBucket.closed;

  // A bucket that fails goes to the back once, so it never hides the others; failing again it is the retry row.
  static PagedFetch<TripEnquiryModel> chain(QuoteEnquiryPager pager) => (String? cursor, {bool force = false}) async {
        final queue = cursor == null
            ? [for (var i = 0; i < buckets.length; i++) <Object?>[i, null, false]]
            : [for (final q in jsonDecode(cursor) as List) List<Object?>.from(q as List)];
        final head = queue.removeAt(0);
        final inner = head[1] as String?;
        var items = const <TripEnquiryModel>[];
        try {
          final page = await pager(buckets[head[0]! as int], inner);
          items = page.items;
          final next = page.nextCursor;
          if (next != null && next != inner) queue.insert(0, [head[0], next, false]);
        } catch (_) {
          if (head[2] == true || queue.every((q) => q[2] == true)) rethrow;
          queue.add([head[0], inner, true]);
        }
        return KeysetPage(items: items, nextCursor: queue.isEmpty ? null : jsonEncode(queue));
      };

  static PagedListController<TripEnquiryModel> listOf({QuoteEnquiryLoader? loader, QuoteEnquiryPager? pager}) => PagedListController(
        fetch: chain(pager ?? (loader == null ? ownerPage : (b, _) async => KeysetPage(items: await loader(b)))),
        idOf: (e) => e.id,
        visible: isOpen,
      );

  static Future<QuotePrefill?> pick(BuildContext context, {List<TripEnquiryModel>? enquiries, QuoteEnquiryLoader? loader, QuoteEnquiryPager? pager}) =>
      SheetFrame.show<QuotePrefill>(context, builder: (_) => QuoteEnquiryPickSheet(enquiries: enquiries, loader: loader, pager: pager));

  @override
  State<QuoteEnquiryPickSheet> createState() => _QuoteEnquiryPickSheetState();
}

class _QuoteEnquiryPickSheetState extends State<QuoteEnquiryPickSheet> {
  PagedListController<TripEnquiryModel>? _pages;

  @override
  void initState() {
    super.initState();
    if (widget.enquiries == null) _pages = QuoteEnquiryPickSheet.listOf(loader: widget.loader, pager: widget.pager)..load();
  }

  @override
  void dispose() {
    _pages?.dispose();
    super.dispose();
  }

  String _sub(TripEnquiryModel e) {
    final g = StayWorkFormat.guests(e);
    return [StayWorkFormat.dates(e), if (g > 0) StayWorkStrings.guests(g)].join(' · ');
  }

  static Widget _skeleton() => Padding(
        padding: DS.insets(t: 10, b: 8),
        child: const Column(mainAxisSize: MainAxisSize.min, children: [SkeletonListRow(twoLines: true), SkeletonListRow(twoLines: true), SkeletonListRow(twoLines: true)]),
      );

  Widget _body() {
    final pages = _pages;
    if (pages == null) return _rows(widget.enquiries!);
    return Obx(() {
      final state = pages.state.value;
      final items = pages.items.toList();
      if (state == PagedState.idle || state == PagedState.loading) return _skeleton();
      if (state == PagedState.failed || state == PagedState.offline) {
        return Padding(
          padding: DS.sym(v: 16),
          child: Center(child: TextLink(label: PagingStrings.loadMoreFailed, onTap: pages.load)),
        );
      }
      if (items.isEmpty && pages.hasMore) return pages.moreFailed.value ? PagedFooter(controller: pages) : _skeleton();
      return Column(mainAxisSize: MainAxisSize.min, children: [_rows(items), PagedInScrollTail(controller: pages)]);
    });
  }

  Widget _rows(List<TripEnquiryModel> items) {
    if (items.isEmpty) return Padding(padding: DS.sym(v: 16), child: Text(StayQuoteStrings.noEnquiries, style: QuoteText.body.copyWith(color: Ink3D.sub)));
    return QuotePlainRowsCard(
      margin: DS.insets(t: 10, b: 8),
      radius: OwnerUi.radius,
      rows: [
        for (final e in items)
          QuotePlainRow(
            title: StayEnquiryFormat.guest(e),
            sub: _sub(e),
            semantics: StayEnquiryFormat.guest(e),
            trailing: Icon(Icons.chevron_right_rounded, size: DS.s(20), color: Ink3D.hint),
            onTap: () => Navigator.of(context).pop(QuotePrefill.fromEnquiry(e)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => SheetFrame(tone: ListingTone.indigo, title: StayQuoteStrings.chooseEnquiry, child: _body());
}
