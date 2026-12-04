import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/auth_controller.dart';
import '../../../controllers/report_controller.dart';
import '../../../design/design.dart';
import '../../../design/extra/ext_details.dart';
import '../../../design/extra/ext_journeys.dart';
import '../../../models/browse_item.dart';
import '../../../services/listing_share_service.dart';
import '../../../utils/app_toast.dart';
import '../../../utils/contact_message.dart';
import '../../../utils/dio_error_mapper.dart';
import '../../../utils/photo_url.dart';
import '../../../widgets/detail_action_bar.dart';
import '../../../widgets/listing_contact_actions.dart';
import '../../../widgets/scroll_reveal_bar.dart';
import '../../../widgets/report_listing_sheet.dart';
import '../models/taxi_detail_model.dart';
import '../models/taxi_owner_model.dart';
import '../taxi_option_sets.dart';
import 'taxi_browse_repository.dart';
import 'taxi_card.dart';
import 'taxi_detail_strings.dart';
import '../../../widgets/empty_section_line.dart';

final _kTone = ListingTone.indigo;

class TaxiDetailScreen extends StatefulWidget {
  const TaxiDetailScreen({super.key});
  @override
  State<TaxiDetailScreen> createState() => _TaxiDetailScreenState();
}

class _TaxiDetailScreenState extends State<TaxiDetailScreen> with TickerProviderStateMixin {
  static const double _pillText = 13;
  final _auth = Get.find<AuthController>();
  final _isSharing = false.obs;
  late final AnimationController _anim;
  late final String _id;
  int? _matchedFare;
  String? _matchedToName;
  String? _whatsAppMessage;
  TaxiDetailModel? _taxi;
  bool _loading = true;
  bool _notFound = false;
  final _scroll = ScrollController();
  final _photoIndex = ValueNotifier<int>(0);
  final _reveal = RevealBarController();

  bool get _isOwner => _taxi != null && _auth.user.value?.id == _taxi!.userId;

  static const double _photoHeight = 200;

  @override
  void initState() {
    super.initState();
    _anim = SetupKit.controller(this);
    final args = Get.arguments;
    if (args is Map) {
      _id = args['id'] as String;
      final fare = args['matchedFare'];
      _matchedFare = fare is num ? fare.toInt() : null;
      final to = args['matchedToName'];
      _matchedToName = to is String && to.isNotEmpty ? to : null;
      _whatsAppMessage = args['whatsAppMessage'] as String?;
    } else {
      _id = args as String;
    }
    _reveal.attach(_scroll);
    _load();
  }

  @override
  void dispose() {
    _anim.dispose();
    _scroll.dispose();
    _photoIndex.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _loaded() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) SetupKit.play(_anim, context, restart: true);
    });
  }

  void _retry() {
    setState(() => _loading = true);
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await const TaxiBrowseRepository().getById(_id);
      if (mounted) {
        setState(() {
          _taxi = t;
          _notFound = false;
          _loading = false;
        });
        _loaded();
      }
    } catch (e) {
      final status = e is DioException ? e.response?.statusCode : null;
      if (status != 401 && status != 404) {
        final message = DioErrorMapper.toMessage(e, 'Could not load the taxi.');
        if (!ToastLane.showInHost(ToastKind.error, message)) AppToast.error(message);
      }
      if (mounted) {
        setState(() {
          _notFound = status == 404;
          _loading = false;
        });
        _loaded();
      }
    }
  }

  Future<void> _share(TaxiDetailModel t) async {
    if (_isSharing.value) return;
    _isSharing.value = true;
    try {
      await shareListing(
        context: context,
        type: 't',
        slug: t.slug!,
        photoUrl: null,
        priceOrArea: t.minFare != null ? 'From ${BrowseItem.inr(t.minFare!)}' : 'Local taxi',
        typeLabel: t.vehicleTypeName,
        locality: t.locality,
      );
    } finally {
      _isSharing.value = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Scaffold(
        backgroundColor: DesignColors.scaffold,
        body: DecoratedBox(
          decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
          child: Stack(children: [
            Column(children: [
              _topRow(),
              ToastSlot(margin: EdgeInsets.fromLTRB(DS.s(18), DS.gv(8), DS.s(18), 0)),
              Expanded(child: _loading ? _buildLoader() : _buildContent()),
            ]),
            if (!_loading && _taxi != null && !_isOwner)
              Positioned(left: 0, right: 0, bottom: 0, child: ScrollRevealBar(controller: _reveal, child: _buildActionBar()!)),
          ]),
        ),
      ),
      Obx(() => _isSharing.value ? Positioned.fill(child: DetailSharingOverlay(tone: _kTone)) : const SizedBox.shrink()),
    ]);
  }

  Widget _topRow() {
    final t = _loading ? null : _taxi;
    final canShare = t != null && !_isOwner && t.slug != null;
    return KitStatusBar(
      lightIcons: false,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: DS.insets(l: 18, t: 8, r: 18),
          child: Row(children: [
            Tap3D(
              key: FlowHeader.backKey,
              onTap: () => Get.back(),
              label: 'Back',
              exclude: true,
              child: Container(
                width: HeaderButton3D.size,
                height: HeaderButton3D.size,
                decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
                child: Icon(Icons.chevron_left_rounded, size: HeaderButton3D.art, color: _kTone.text),
              ),
            ),
            const Spacer(),
            if (canShare)
              WhitePillButton(
                key: const ValueKey('taxi-share'),
                tone: _kTone,
                label: 'Share',
                icon: Icons.ios_share_rounded,
                height: 44,
                fontSize: _pillText,
                expand: false,
                onTap: () => _share(t),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _buildLoader() => DetailSkeleton(heroHeight: DS.s(_photoHeight), taxi: true);

  Widget _buildContent() {
    if (_taxi == null) {
      return TemplateEntrance(
        animation: templateInterval(_anim, 0, 1),
        animationController: _anim,
        child: ListView(
          padding: EdgeInsets.only(top: DS.gv(12)),
          children: [
            _notFound
                ? StateCard3D(tone: _kTone, art: ListingArt.taxi, title: 'Taxi not found', message: 'It may be offline now')
                : StateCard3D(
                    tone: _kTone,
                    art: ListingArt.taxi,
                    title: "Couldn't load the taxi",
                    message: 'Please try again',
                    actionLabel: 'Retry',
                    onAction: _retry,
                  ),
          ],
        ),
      );
    }
    final t = _taxi!;
    final matched = _matchedFare != null && _matchedToName != null;
    final category = TaxiOptionSets.categoryLabel(t.vehicleCategory);
    final kind = (category.isNotEmpty ? category : t.vehicleTypeName).replaceAll(' ', ' ');
    final sections = <Widget>[
      DetailTitleCard(
        tone: _kTone,
        eyebrow: TaxiDetailStrings.tag,
        place: _baseCity(t),
        title: '${t.driverName} · $kind',
        caption: matched ? TaxiDetailStrings.to(_matchedToName!) : TaxiDetailStrings.from,
        value: matched ? BrowseItem.inr(_matchedFare!) : (t.minFare != null ? BrowseItem.inr(t.minFare!) : 'On request'),
        compact: true,
        showArt: false,
      ),
      _vehicleCard(t),
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const TitleRow3D(title: 'Routes and fares'),
        if (t.routes.isEmpty) const EmptySectionLine(TaxiDetailStrings.noRoutes) else ..._routeCards(t),
      ]),
      DetailPosted(text: 'Posted ${_timeAgo(t.createdAt)}'),
    ];
    return _reveal.wrap(CustomScrollView(
      controller: _scroll,
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_isOwner && !t.isAvailable) _hiddenBanner(),
            _photoCard(t),
            for (var i = 0; i < sections.length; i++)
              TemplateEntrance(
                animation: templateInterval(_anim, i, sections.length),
                animationController: _anim,
                child: sections[i],
              ),
            Gap.v(28),
          ]),
        ),
        RevealBarPad(_reveal),
      ],
    ));
  }

  Widget _hiddenBanner() => Container(
        margin: DS.gapInsets(l: 18, t: 12, r: 18),
        padding: DS.sym(h: 16, v: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: JourneyInk.warnFill, borderRadius: DS.circular(24)),
        child: Text('Hidden from search', textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w700, JourneyInk.warnText, letterSpacing: 0)),
      );

  Widget _photoCard(TaxiDetailModel t) => PlainCard(
        key: const Key('taxi-hero'),
        padding: EdgeInsets.zero,
        clip: true,
        child: SizedBox(
          height: DS.s(_photoHeight),
          child: Stack(children: [
            Positioned.fill(child: _photos(t)),
            if (t.photos.length > 1)
              Positioned(
                bottom: DS.s(10),
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: ValueListenableBuilder<int>(
                    valueListenable: _photoIndex,
                    builder: (context, i, _) => Row(
                      key: const Key('taxi-hero-dots'),
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var n = 0; n < t.photos.length; n++)
                          Container(
                            margin: DS.sym(h: 3),
                            width: DS.s(n == i ? 20 : 8),
                            height: DS.s(8),
                            decoration: BoxDecoration(color: n == i ? _kTone.text : DesignColors.brandRing, borderRadius: DS.circular(4)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );

  Widget _photo(TaxiDetailModel t, String? url) {
    final fallback = Center(child: Art3D(asset: TaxiVehicleIcon.assetFor(t.vehicleTypeName), size: 140));
    final src = PhotoUrl.parse(url);
    if (src == null) return fallback;
    return CachedNetworkImage(imageUrl: src, fit: BoxFit.cover, placeholder: (_, _) => fallback, errorWidget: (_, _, _) => fallback);
  }

  Widget _photos(TaxiDetailModel t) {
    if (t.photos.length < 2) return _photo(t, t.photos.isEmpty ? null : t.photos.first);
    return PageView.builder(
      key: const Key('taxi-hero-gallery'),
      itemCount: t.photos.length,
      onPageChanged: (i) => _photoIndex.value = i,
      itemBuilder: (_, i) => _photo(t, t.photos[i]),
    );
  }

  String _baseCity(TaxiDetailModel t) =>
      t.cityName?.isNotEmpty == true ? t.cityName! : (t.districtName?.isNotEmpty == true ? t.districtName! : '');

  Widget _vehicleCard(TaxiDetailModel t) {
    final rows = <DetailInfo>[
      if (t.plateDisplay.isNotEmpty) DetailInfo(ListingArt.clipboard, 'Number plate', t.plateDisplay),
      if (t.seats != null) DetailInfo(DetailArt.automobile, 'Seats', '${TaxiOptionSets.seatsLabel(t.seats!)} seats'),
      DetailInfo(ListingArt.roundPushpin, 'Base', _baseCity(t)),
      if (t.localDayRate != null)
        DetailInfo(ListingArt.worldMap, 'Local sightseeing',
            '${TaxiOptionSets.localRateLabel(t.localDayRate!)}${t.localDayKm != null ? ' · ${t.localDayKm} km/day' : ''}'),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const TitleRow3D(title: 'Vehicle'),
      DetailInfoCard(tone: _kTone, rows: rows, top: 0),
    ]);
  }

  bool _isMatchedRoute(TaxiRouteModel r) {
    final to = _matchedToName;
    if (to == null || _matchedFare != r.fare) return false;
    final key = to.trim().toLowerCase();
    return r.toName.trim().toLowerCase() == key || r.fromName.trim().toLowerCase() == key;
  }

  List<Widget> _routeCards(TaxiDetailModel t) {
    final matchIndex = t.routes.indexWhere(_isMatchedRoute);
    return [
      for (var i = 0; i < t.routes.length; i++) _routeCard(t.routes[i], i == matchIndex),
    ];
  }

  Widget _routeCard(TaxiRouteModel r, bool matched) {
    final tag = TaxiOptionSets.tripLabel(r.tripType);
    return PlainCard(
      border: matched ? _kTone.g2 : null,
      child: Row(children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${r.fromName} to ${r.toName}', style: Ink3D.text(14.5, FontWeight.w700, Ink3D.title, letterSpacing: 0)),
              if (tag.isNotEmpty) ...[Gap.v(6), TaxiTag(tag)],
            ],
          ),
        ),
        Gap.h(10),
        Text(BrowseItem.inr(r.fare), style: Ink3D.text(18, FontWeight.w700, _kTone.text, letterSpacing: 0)),
      ]),
    );
  }

  static String _timeAgo(DateTime dt) {
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    String unit(int n, String word) => '$n $word${n == 1 ? '' : 's'} ago';
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inHours < 1) return unit(diff.inMinutes, 'minute');
    if (diff.inDays < 1) return unit(diff.inHours, 'hour');
    if (diff.inDays < 7) return unit(diff.inDays, 'day');
    if (diff.inDays < 30) return unit(diff.inDays ~/ 7, 'week');
    if (diff.inDays < 365) return unit(diff.inDays ~/ 30, 'month');
    return unit(diff.inDays ~/ 365, 'year');
  }

  Widget? _buildActionBar() {
    if (_isOwner) return null;
    final t = _taxi!;
    final reportCtrl = Get.find<ReportController>();
    return Obx(() {
      final reportedLocally = reportCtrl.reportedListingIds.contains(t.id);
      return DetailActionBar(
        ownerPhone: t.hasContact ? t.contactPhone : null,
        whatsAppPhone: t.hasContact ? (t.whatsAppNumber ?? t.contactPhone) : null,
        whatsAppMessage: _whatsAppMessage ?? ContactMessage.taxi(vehicle: t.vehicleTypeName, customer: ListingContactActions.customer()),
        isOwner: false,
        showDirections: false,
        reportLabel: 'Report this listing',
        safetyText: TaxiOptionSets.safetyLine,
        onReport: (t.hasReported || reportedLocally)
            ? null
            : () => ReportListingSheet.show(context, listingId: t.id, listingType: 'Taxi'),
        calm: true,
      );
    });
  }
}

class DetailSharingOverlay extends StatelessWidget {
  const DetailSharingOverlay({super.key, required this.tone, this.message = 'Sharing...'});

  final ListingTone tone;
  final String message;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      onVerticalDragStart: (_) {},
      child: Semantics(
        liveRegion: true,
        container: true,
        label: message,
        child: ColoredBox(
          color: DesignColors.scrim,
          child: Center(
            child: Container(
              padding: DS.insets(l: 34, t: 24, r: 34, b: 24),
              decoration: BoxDecoration(
                color: DesignColors.surface,
                borderRadius: DS.circular(24),
                boxShadow: DS.shadows(ShadowTokens.elev3),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: DS.s(42),
                  height: DS.s(42),
                  child: CircularProgressIndicator(strokeWidth: DS.s(4), color: tone.g2, backgroundColor: DesignColors.tint(tone.haloBase, Alpha.soft)),
                ),
                Gap.v(14),
                ExcludeSemantics(
                  child: Material(
                    type: MaterialType.transparency,
                    child: Text(message, maxLines: 1, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
