import 'package:get/get.dart';
import '../config/error_messages.dart';
import '../models/city_model.dart';
import '../models/listing_report_model.dart';
import '../services/api_service.dart';
import '../utils/app_toast.dart';
import '../utils/keyset_page.dart';

class ReportController extends GetxController {
  final reportReasons = <ReportReasonModel>[].obs;
  final reportedListingIds = <String>{}.obs;
  bool reasonsFailed = false;

  @override
  void onInit() {
    super.onInit();
    loadReportReasons();
  }

  Future<void> loadReportReasons() async {
    reasonsFailed = false;
    try {
      final res = await ApiService.get('/admin/report-reasons');
      reportReasons.value = (res['data'] as List).map((e) => ReportReasonModel.fromJson(e)).toList();
    } catch (_) {
      reasonsFailed = true;
    }
  }

  static String basePath(String listingType) => switch (listingType) {
        'Stay' => '/stays',
        'Taxi' => '/taxis',
        _ => throw ArgumentError.value(listingType, 'listingType'),
      };

  Future<bool> submitReport({
    required String listingId,
    required String listingType, // 'Stay' | 'Taxi'
    required String reasonId,
    required String details,
    String? tripEnquiryId,
  }) async {
    try {
      final path = '${basePath(listingType)}/$listingId/report';
      await ApiService.post(path, {'reasonId': reasonId, 'details': details, 'tripEnquiryId': ?tripEnquiryId});
      reportedListingIds.add(listingId);
      return true;
    } catch (e) {
      ErrorMessages.show(e, action: ErrorAction.reportListing, fallback: 'Could not submit report. Please try again.');
      return false;
    }
  }

  static const String listingLoadFailed = 'Could not load reports. Please try again.';
  static const String filedLoadFailed = 'Could not load your reports. Please try again.';

  /// Reports on my stay or taxi, newest first, 20 per page. Throws; only a failed first page says so in a toast.
  Future<KeysetPage<ListingReportModel>> listingReportsPage(String listingId, String listingType, {String? cursor}) =>
      _page('${basePath(listingType)}/$listingId/reports', cursor, listingLoadFailed);

  /// The reports I filed, same paging.
  Future<KeysetPage<ListingReportModel>> filedReportsPage({String? cursor}) => _page('/users/reports', cursor, filedLoadFailed);

  Future<KeysetPage<ListingReportModel>> _page(String path, String? cursor, String message) async {
    try {
      final res = await ApiService.get(path, params: cursor == null ? null : {'cursor': cursor});
      return KeysetPage.parse(res['data'], ListingReportModel.fromJson);
    } catch (_) {
      if (cursor == null) AppToast.error(message);
      rethrow;
    }
  }
}
