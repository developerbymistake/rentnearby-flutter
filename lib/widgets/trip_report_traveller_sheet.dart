import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import '../features/buddy/buddies/data/buddies_api.dart';
import '../features/buddy/buddies/models/buddy_models.dart';
import '../features/buddy/shared/buddy_result.dart';
import '../features/trip/data/trip_enquiry_repository.dart';
import '../features/trip/models/trip_enquiry_model.dart';
import '../features/trip/trip_strings.dart';
import '../utils/app_toast.dart';
import '../utils/dio_error_mapper.dart';
import '../utils/input_formatters.dart';

class TripReportTravellerSheet {
  static Future<bool> show(BuildContext context, {required TripEnquiryModel enquiry, BuddiesApi api = const BuddiesApi()}) async {
    final sent = await SheetFrame.show<bool>(context, builder: (_) => _ReportBody(enquiry: enquiry, api: api));
    return sent == true;
  }
}

class _ReportBody extends StatefulWidget {
  const _ReportBody({required this.enquiry, required this.api});

  final TripEnquiryModel enquiry;
  final BuddiesApi api;

  @override
  State<_ReportBody> createState() => _ReportBodyState();
}

class _ReportBodyState extends State<_ReportBody> {
  static const int _detailsMax = 500;

  final _details = TextEditingController();
  String? _reasonId;
  List<ReportReason> _reasons = const [];
  bool _loading = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadReasons();
  }

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _loadReasons() async {
    setState(() => _loading = true);
    // Person reasons (scope=User): the report is about the traveller, not a listing.
    final result = await widget.api.reportReasons();
    if (!mounted) return;
    setState(() {
      if (result is BuddyOk<List<ReportReason>>) _reasons = result.value;
      _loading = false;
    });
  }

  Future<void> _submit() async {
    final reason = _reasonId;
    if (reason == null || _saving) return;
    setState(() => _saving = true);
    try {
      final text = _details.text.trim();
      await const TripEnquiryRepository().reportTraveller(
        widget.enquiry.id,
        reasonId: reason,
        details: text.isEmpty ? null : text,
      );
      if (!mounted) return;
      AppToast.success(TripStrings.reportSent);
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      if (DioErrorMapper.isNetworkError(e)) {
        AppToast.error(TripStrings.noNetwork);
      } else if (DioErrorMapper.errorType(e) == TripEnquiryErrorTypes.enquiryClosed) {
        AppToast.warning(DioErrorMapper.toMessage(e, TripStrings.couldNotLoad, showRawMessageForStatusCodes: {409}));
      } else if (e is DioException && e.response?.statusCode == 409) {
        AppToast.info(TripStrings.alreadyReportedTraveller);
      } else {
        AppToast.error(DioErrorMapper.toMessage(e, TripStrings.couldNotLoad, showRawMessageForStatusCodes: {400, 403, 429}));
      }
    }
  }

  static final ListingTone _tone = ListingTone.indigo;
  static const List<String> _arts = [ListingArt.clipboard, ListingArt.roundPushpin, ListingArt.speechBalloon, ListingArt.calendar, ListingArt.moneyBag, ListingArt.compass];

  @override
  Widget build(BuildContext context) {
    final name = widget.enquiry.traveller.name?.trim();
    return Sheet3D(
      tone: _tone,
      grip: true,
      footnote: _reasonId == null ? TripStrings.pickReason : TripStrings.reportFooter,
      footer: GradientPillButton(
        tone: _tone,
        label: TripStrings.sendReport,
        loading: _saving,
        enabled: _reasonId != null && _reasons.isNotEmpty,
        offColor: DesignColors.progressTrack,
        offLabelColor: Form3D.todoText,
        onTap: _reasonId == null || _saving || _reasons.isEmpty ? null : _submit,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ArtSheetBody(title: TripStrings.reportTraveller, art: ListingArt.roundPushpin, body: name == null || name.isEmpty ? null : name),
          Gap.v(12),
          if (_reasons.isEmpty)
            _reasonsEmpty()
          else
            for (var i = 0; i < _reasons.length; i++)
              BigOptionRow(
                title: _reasons[i].name,
                leading: ExcludeSemantics(child: Art3D(asset: _arts[i % _arts.length], size: 32, shadowBlur: 3, shadowOffset: const Offset(2, 3))),
                compact: true,
                outlined: true,
                check: true,
                selected: _reasonId == _reasons[i].id,
                onTap: _saving ? null : () => setState(() => _reasonId = _reasons[i].id),
              ),
          PillField(
            tone: _tone,
            controller: _details,
            enabled: !_saving,
            label: TripStrings.note,
            firstLabel: false,
            maxLength: _detailsMax,
            counterText: '',
            minLines: 2,
            maxLines: 4,
            inputFormatters: noEmojiInputFormatters,
          ),
        ],
      ),
    );
  }

  Widget _reasonsEmpty() {
    if (_loading) {
      return Column(children: [
        for (var i = 0; i < 3; i++) Padding(padding: EdgeInsets.only(top: DS.gv(12)), child: SkeletonBox(height: DS.s(70), radius: DS.radius(20))),
      ]);
    }
    return StateCard3D(
      tone: _tone,
      art: ListingArt.worldMap,
      title: TripStrings.couldNotLoad,
      actionLabel: TripStrings.retry,
      onAction: _loadReasons,
      layout: StateLayout.plain,
    );
  }
}
