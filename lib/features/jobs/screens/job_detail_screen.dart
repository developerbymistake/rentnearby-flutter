import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_jobs.dart';
import '../jobs_colors.dart';
import '../../../config/app_routes.dart';
import '../../../controllers/auth_controller.dart';
import '../../../controllers/report_controller.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/dio_error_mapper.dart';
import '../../../utils/money_format.dart';
import '../../../widgets/detail_action_bar.dart';
import '../../../widgets/scroll_reveal_bar.dart';
import '../../../widgets/report_listing_sheet.dart';
import '../data/jobs_repository.dart';
import '../models/job_detail_model.dart';
import '../widgets/jobs_ui.dart';
import '../../../widgets/empty_section_line.dart';

class JobDetailScreen extends StatefulWidget {
  const JobDetailScreen({super.key});

  @visibleForTesting
  static Widget Function(String url)? photoOverride;
  @override
  State<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends State<JobDetailScreen> {
  ListingTone get _look => JobsUi.look;
  static const double _heroHeight = 200;
  static const double _ownerHeroHeight = 260;
  static const double _barHeight = 64;
  static const double _fadeStart = 120;
  static const double _fadeSpan = 60;
  static const SystemUiOverlayStyle _darkIcons = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  );

  final _auth = Get.find<AuthController>();
  final _scroll = ScrollController();
  final _fade = ValueNotifier<double>(0);
  final _reveal = RevealBarController();
  late final String _id;
  JobDetailModel? _job;
  bool _loading = true;
  bool _notFound = false;

  bool get _isOwner => _job != null && (_job!.isOwner || _auth.user.value?.id == _job!.ownerUserId);

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    _id = args is Map ? args['id'] as String : args as String;
    _scroll.addListener(_onScroll);
    _reveal.attach(_scroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _fade.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _onScroll() {
    _fade.value = ((_scroll.offset - DS.s(_fadeStart)) / DS.s(_fadeSpan)).clamp(0.0, 1.0);
  }

  void _retry() {
    setState(() => _loading = true);
    _load();
  }

  Future<void> _load() async {
    try {
      final j = await const JobsRepository().getById(_id);
      if (mounted) setState(() { _job = j; _loading = false; });
    } catch (e) {
      final status = e is DioException ? e.response?.statusCode : null;
      if (status != 401 && status != 404) AppToast.error(DioErrorMapper.toMessage(e, 'Could not load the job.'));
      if (mounted) setState(() { _notFound = status == 404; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JobsLook.pageColor,
      body: _loading ? _buildLoader() : _buildContent(),
    );
  }

  Widget _backButton() => JobsBackButton(tone: _look, onTap: () => Get.back());

  Widget _buildLoader() {
    final top = MediaQuery.paddingOf(context).top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _darkIcons,
      child: Stack(
        children: [
          SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(DS.s(18), top + DS.s(_barHeight), DS.s(18), 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TemplatePlaceholder(height: DS.s(_heroHeight), radius: DS.radius(PlainCard.radius)),
              Gap.v(18),
              SkeletonBox(height: DS.s(14), width: DS.s(120)),
              Gap.v(12),
              SkeletonBox(height: DS.s(28)),
              Gap.v(18),
              SkeletonBox(height: DS.s(330), radius: DS.radius(24)),
              Gap.v(24),
              SkeletonBox(height: DS.s(110), radius: DS.radius(24)),
            ]),
          ),
          Positioned(top: top + DS.s(9), left: DS.s(18), child: _backButton()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_job == null) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: _darkIcons,
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: DS.insets(l: 18, t: 9, r: 18), child: _backButton()),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: _notFound
                      ? JobsStateBlock(
                          tone: _look,
                          art: ListingArt.worldMap,
                          title: 'Job not found',
                          message: 'It may be closed',
                        )
                      : JobsStateBlock(
                          tone: _look,
                          art: ListingArt.compass,
                          title: "Couldn't load the job",
                          message: 'Please try again',
                          actionLabel: 'Retry',
                          onAction: _retry,
                        ),
                ),
              ),
            ),
          ]),
        ),
      );
    }
    final j = _job!;
    final top = MediaQuery.paddingOf(context).top;
    final children = <Widget>[
      if (!j.isActive)
        Padding(
          padding: EdgeInsets.only(top: DS.gv(14)),
          child: const JobsNoteCard(art: ListingArt.locked, text: 'This job is closed'),
        ),
      Padding(padding: EdgeInsets.only(top: DS.gv(18)), child: _titleRow(j)),
      Padding(padding: EdgeInsets.only(top: DS.gv(18)), child: _infoCard(j)),
      Padding(
          padding: EdgeInsets.only(top: DS.gv(24)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(header: true, child: Text('About this job', style: Ink3D.text(16, FontWeight.w700, Ink3D.title))),
            Gap.v(8),
            if (j.description.isEmpty)
              const EmptySectionLine('No description yet', padding: EdgeInsets.zero)
            else
              Text(j.description, style: Ink3D.text(14, FontWeight.w400, JobsLook.about, letterSpacing: 0, height: 1.6)),
          ]),
        ),
      Padding(padding: EdgeInsets.only(top: DS.gv(14)), child: JobsArtLine(art: ListingArt.calendar, text: j.postedAgoLong)),
    ];
    return Stack(children: [
      _reveal.wrap(CustomScrollView(
        controller: _scroll,
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: _isOwner
                ? _ownerHero(j, top)
                : Padding(
                    padding: EdgeInsets.fromLTRB(DS.s(18), top + DS.s(_barHeight), DS.s(18), 0),
                    child: _buildHero(j),
                  ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(DS.s(18), 0, DS.s(18), DS.gv(28)),
              child: StaggerColumn(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
          RevealBarPad(_reveal),
        ],
      )),
      Positioned(top: 0, left: 0, right: 0, child: _topBar(j, top)),
      if (!_isOwner) Positioned(left: 0, right: 0, bottom: 0, child: ScrollRevealBar(controller: _reveal, child: _buildActionBar()!)),
    ]);
  }

  Widget _topBar(JobDetailModel j, double top) {
    return ValueListenableBuilder<double>(
      valueListenable: _fade,
      builder: (_, t, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _isOwner && t < 0.5 ? ModuleHeader.lightIcons : _darkIcons,
        child: SizedBox(
          height: top + DS.s(_barHeight),
          child: Stack(children: [
            Positioned.fill(
              child: Opacity(
                opacity: t,
                child: DecoratedBox(decoration: BoxDecoration(color: DesignColors.surface, boxShadow: DS.shadows(JobsLook.card3))),
              ),
            ),
            if (!_isOwner)
              Positioned.fill(
                child: IgnorePointer(
                  child: Opacity(opacity: 1 - t, child: ColoredBox(color: JobsLook.pageColor)),
                ),
              ),
            Positioned(top: top + DS.s(9), left: DS.s(18), child: _backButton()),
            Positioned(
              top: top,
              left: DS.s(78),
              right: DS.s(18),
              height: DS.s(_barHeight),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Opacity(
                  opacity: t,
                  child: Text(j.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _ownerTitleRow(JobDetailModel j) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: DS.gh(8), runSpacing: DS.gv(8), children: [
        JobsTagPill(tone: _look, label: 'JOB', solid: true),
        JobsTagPill(tone: _look, label: j.experienceLabel),
      ]),
      Gap.v(12),
      LayoutBuilder(builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final titleStyle = Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.25);
        final salaryMax = constraints.maxWidth * 0.45;
        final salaryText = _salaryText(j);
        final salaryW = (KitText.widthOf(salaryText, Ink3D.text(19, FontWeight.w700, _look.text, letterSpacing: 0), scaler) +
                KitText.widthOf(j.salaryUnit, Ink3D.text(12, FontWeight.w500, Ink3D.grey, letterSpacing: 0), scaler))
            .clamp(0.0, salaryMax);
        var longest = 0.0;
        for (final w in j.title.split(RegExp(r'\s+'))) {
          final x = KitText.widthOf(w, titleStyle, scaler);
          if (x > longest) longest = x;
        }
        final artW = DS.s(52) + DS.gh(8);
        final titleMax = constraints.maxWidth - artW - DS.gh(18);
        final salaryBox = (titleMax - longest * 0.9).clamp(salaryW * 0.85, salaryW).toDouble();
        final stacked = longest * 0.8 > titleMax - salaryBox;
        final salary = Column(crossAxisAlignment: stacked ? CrossAxisAlignment.start : CrossAxisAlignment.end, children: [
          Text('SALARY', maxLines: 1, style: Ink3D.text(11, FontWeight.w600, Ink3D.grey, letterSpacing: 0.6)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: stacked ? Alignment.centerLeft : Alignment.centerRight,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: salaryText),
                if (j.salaryUnit.isNotEmpty) TextSpan(text: j.salaryUnit, style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
              ]),
              maxLines: 1,
              softWrap: false,
              style: Ink3D.text(19, FontWeight.w700, _look.text, letterSpacing: 0),
            ),
          ),
        ]);
        final title = LayoutBuilder(
          builder: (context, box) => Semantics(
            header: true,
            child: Text(j.title, style: KitText.wholeWords(j.title, titleStyle, box.maxWidth - 2, scaler)),
          ),
        );
        const art = ExcludeSemantics(child: Art3D(asset: ListingArt.briefcase, size: 52, shadowBlur: 3, shadowOffset: Offset(2, 4), shadowAlpha: 0.25));
        if (stacked) {
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [art, Gap.h(8), Expanded(child: title)]),
            Padding(padding: EdgeInsets.only(top: DS.gv(10), left: artW), child: salary),
          ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(child: Row(children: [art, Gap.h(8), Expanded(child: title)])),
          Gap.h(18),
          ConstrainedBox(constraints: BoxConstraints(maxWidth: salaryBox), child: salary),
        ]);
      }),
    ]);
  }

  // The job's owner keeps the earlier layout.
  Widget _titleRow(JobDetailModel j) {
    if (_isOwner) return _ownerTitleRow(j);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Wrap(spacing: DS.gh(8), runSpacing: DS.gv(8), children: [
        JobsTagPill(tone: _look, label: 'JOB', solid: true),
        JobsTagPill(tone: _look, label: j.experienceLabel),
      ]),
      Gap.v(12),
      Row(children: [
        const ExcludeSemantics(child: Art3D(asset: ListingArt.briefcase, size: 52, shadowBlur: 3, shadowOffset: Offset(2, 4), shadowAlpha: 0.25)),
        Gap.h(8),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => Semantics(
              header: true,
              child: Text(j.title, style: KitText.wholeWords(j.title, Ink3D.text(18, FontWeight.w700, Ink3D.title, height: 1.25), box.maxWidth - 2, MediaQuery.textScalerOf(context))),
            ),
          ),
        ),
      ]),
      Gap.v(12),
      Text('SALARY', maxLines: 1, style: Ink3D.text(11, FontWeight.w600, Ink3D.grey, letterSpacing: 0.6)),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: _salaryText(j)),
            if (j.salaryUnit.isNotEmpty) TextSpan(text: j.salaryUnit, style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
          ]),
          maxLines: 1,
          softWrap: false,
          style: Ink3D.text(19, FontWeight.w700, _look.text, letterSpacing: 0),
        ),
      ),
    ]);
  }

  static String _unitUpper(int n) {
    final b = Money.body(n);
    return b.endsWith('k') ? '${b.substring(0, b.length - 1)}K' : b;
  }

  static String _salaryText(JobDetailModel j) {
    final min = j.minSalary, max = j.maxSalary;
    if (min <= 0 && max <= 0) return j.salaryCompact;
    if (min == max || min <= 0 || max <= 0) return '${Money.symbol}${_unitUpper(max > 0 ? max : min)}';
    return '${Money.symbol}${_unitUpper(min)} - ${_unitUpper(max)}';
  }

  void _openStay(JobDetailModel j) => Get.toNamed(AppRoutes.stayDetail, arguments: {'id': j.stayListingId});

  Widget _ownerHero(JobDetailModel j, double top) {
    final url = j.coverPhotoUrl;
    final h = DS.s(_ownerHeroHeight) + top;
    final hasPhoto = url != null && url.isNotEmpty;
    return JobsDetailHero(
      tone: _look,
      height: h,
      onTap: j.stayListingId.isEmpty ? null : () => _openStay(j),
      photo: !hasPhoto
          ? null
          : JobDetailScreen.photoOverride?.call(url) ??
            CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) => TemplatePlaceholder(height: h, radius: 0),
              errorWidget: (_, _, _) => DecoratedBox(decoration: BoxDecoration(gradient: _look.gradient)),
            ),
    );
  }

  Widget _buildHero(JobDetailModel j) {
    final url = j.coverPhotoUrl;
    final h = DS.s(_heroHeight);
    final hasPhoto = url != null && url.isNotEmpty;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(gradient: _look.gradient),
      child: Center(
        child: ExcludeSemantics(
          child: Art3D(asset: ListingArt.briefcase, size: 132, shadowBlur: 8, shadowOffset: const Offset(6, 10), shadowAlpha: 0.3),
        ),
      ),
    );
    final card = Container(
      height: h,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(PlainCard.radius), boxShadow: DS.shadows(JobsLook.card3)),
      child: !hasPhoto
          ? fallback
          : JobDetailScreen.photoOverride?.call(url) ??
              CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) => TemplatePlaceholder(height: h, radius: 0),
                errorWidget: (_, _, _) => fallback,
              ),
    );
    if (j.stayListingId.isEmpty) return card;
    return Tap3D(onTap: () => _openStay(j), label: j.stayName, child: card);
  }

  Widget _infoCard(JobDetailModel j) {
    final jobTypeShift = [j.jobTypeName, j.shiftTypeName].where((e) => e.isNotEmpty).join(' · ');
    return JobsInfoCard(children: [
      JobsInfoRow(tone: _look, art: ListingArt.briefcase, label: 'Job role', value: j.roleName, divider: false, tile: _isOwner),
      JobsInfoRow(
        tone: _look,
        art: ListingArt.stay,
        label: 'Stay',
        value: j.stayName,
        tile: _isOwner,
        onTap: j.stayListingId.isEmpty ? null : () => _openStay(j),
      ),
      JobsInfoRow(tone: _look, art: ListingArt.roundPushpin, label: 'Location', value: j.placeLabel, tile: _isOwner),
      JobsInfoRow(tone: _look, art: ListingArt.seedling, label: 'Experience', value: j.experienceDetail, tile: _isOwner),
      JobsInfoRow(tone: _look, art: ListingArt.alarmClock, label: 'Job type · Shift', value: jobTypeShift, tile: _isOwner),
      JobsInfoRow(tone: _look, art: ListingArt.moneyBag, label: 'Salary type', value: j.salaryTypeName, tile: _isOwner),
    ]);
  }

  Widget? _buildActionBar() {
    if (_isOwner) return null;
    final j = _job!;
    final reportCtrl = Get.find<ReportController>();
    final canContact = j.isActive && j.hasContact;
    return Obx(() {
      final reported = reportCtrl.reportedListingIds.contains(j.stayListingId) || j.hasReportedStay;
      return DetailActionBar(
        ownerPhone: canContact ? j.contactPhone : null,
        whatsAppPhone: canContact ? j.whatsAppOrPhone : null,
        isOwner: false,
        showDirections: false,
        reportLabel: 'Report this listing',
        safetyArt: ListingArt.shield,
        safetyText: 'Never pay to get a job. Visit the stay before joining.',
        onReport: reported
            ? null
            : () => ReportListingSheet.show(context, listingId: j.stayListingId, listingType: 'Stay', palette: JobColors.palette),
        palette: JobColors.palette,
      );
    });
  }
}
