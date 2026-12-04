import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../design/design.dart';
import '../../../design/extra/taxi_calm_card.dart';
import '../../../utils/photo_url.dart';
import '../../../widgets/listing_contact_actions.dart';
import '../../../models/browse_item.dart';
import '../../nearby/card_strings.dart';
import '../../nearby/models/nearby_models.dart';
import '../../nearby/nearby_strings.dart';
import '../../nearby/widgets/nearby_label_text.dart';
import '../../trip/trip_strings.dart';
import '../../trip/utils/trip_format.dart';
import '../../trip/widgets/trip_status.dart';
import '../models/taxi_browse_item.dart';
import '../taxi_option_sets.dart';

class TaxiCard extends StatelessWidget {
  final TaxiBrowseItem item;
  final VoidCallback onOpen;
  final VoidCallback? onSelect;
  final bool selected;
  final VoidCallback? onBook;
  final bool booked;
  final VoidCallback? onEnquire;
  final TripDisplayStatus? enquiryStatus;
  final ListingTone? tone;
  final NearbyDistance? distance;
  final String? inLabel;
  final bool plain;

  const TaxiCard({
    super.key,
    required this.item,
    required this.onOpen,
    this.onSelect,
    this.selected = false,
    this.onBook,
    this.booked = false,
    this.onEnquire,
    this.enquiryStatus,
    this.tone,
    this.distance,
    this.inLabel,
    this.plain = false,
  });

  bool get _tripMode => onSelect != null;

  static String vehicleLine(TaxiBrowseItem t) => [
        t.vehicleTypeName,
        if (t.seats != null) '${TaxiOptionSets.seatsLabel(t.seats!)} seats',
      ].where((e) => e.isNotEmpty).join(' · ');

  static const _maxVehicleChars = 22;

  static (String, String?) _vehicleParts(TaxiBrowseItem t) {
    final seats = t.seats == null ? null : '${TaxiOptionSets.seatsLabel(t.seats!)} seats';
    final full = vehicleLine(t);
    if (seats != null && full.length > _maxVehicleChars) return (t.vehicleTypeName, seats);
    return (full, null);
  }

  @override
  Widget build(BuildContext context) {
    final t = item;
    final (vehicle, seatsChip) = _vehicleParts(t);
    final (fareValue, fareUnit) = _fare();
    final reply = _tripMode ? TaxiOptionSets.tripReplyLabelText(t.tripReplyLabel) : '';
    final chips = <String>[
      if (t.isMatch && t.matchedTripType == 'RoundTrip') 'Round trip',
      ?seatsChip,
      if (reply.isNotEmpty) reply,
      if (t.isMatch && t.matchReversed) 'Reverse',
      if (!t.isMatch && t.localDayRate != null && t.localDayKm != null) '${t.localDayKm} km/day',
      if (_tripMode) TripStrings.listed(TripFormat.monthYear(t.createdAt)),
    ];
    final d = distance;
    if (inLabel == null && !_tripMode) {
      return Obx(() => _card(context, t, vehicle, chips, fareValue, fareUnit, d, _browseRow(context)));
    }
    return _card(context, t, vehicle, chips, fareValue, fareUnit, d,
        inLabel != null ? [_goCall(context)] : _enquiryRow());
  }

  Widget _card(BuildContext context, TaxiBrowseItem t, String vehicle, List<String> chips, String? fareValue,
      String? fareUnit, NearbyDistance? d, List<CalmAction> actions) {
    final address = d != null ? CardStrings.addressFor(d) : inLabel;
    final hasAddress = address != null && address.trim().isNotEmpty;
    if (plain && !_tripMode) {
      return _PlainTaxiCard(
        item: t,
        lines: [vehicle, if (!hasAddress) t.locality].where((e) => e.isNotEmpty).toList(),
        chips: chips,
        price: fareValue,
        unit: fareUnit ?? '',
        address: hasAddress ? address : null,
        actions: actions,
        onTap: onOpen,
      );
    }
    return TaxiCalmCard(
      layout: TaxiCalmLayout.listing,
      tag: null,
      title: t.driverName,
      lines: [vehicle, if (!hasAddress) t.locality].where((e) => e.isNotEmpty).toList(),
      photoUrl: t.displayPhotoUrl,
      art: TaxiVehicleIcon.assetFor(t.vehicleTypeName),
      featured: t.isFeatured,
      chips: chips,
      price: fareValue ?? CardStrings.askForFare,
      unit: fareUnit ?? '',
      address: address,
      actions: actions,
      moreActions: _tripMode ? _pickRow() : const [],
      picked: selected || booked,
      onTap: onOpen,
    );
  }

  static String labelFor(NearbyDistance d) =>
      d.isFar ? NearbyStrings.far(d.city, d.state, d.km) : NearbyLabelText.textFor(d, taxi: true);

  static const callKey = ValueKey('taxi-card-call');
  static const whatsAppKey = ValueKey('taxi-card-whatsapp');

  Map<String, dynamic>? get _detailArguments => item.isMatch
      ? {'matchedFare': ?item.matchedFare, 'matchedToName': ?item.matchedToName}
      : null;

  CalmAction _goCall(BuildContext context) => CalmAction(
        kind: CalmActionKind.call,
        label: CardStrings.call,
        itemKey: callKey,
        onTap: () => ListingContactActions.call(context,
            kind: ListingKind.taxi, id: item.id, detailArguments: _detailArguments),
      );

  List<CalmAction> _browseRow(BuildContext context) => [
        CalmAction(
          kind: CalmActionKind.call,
          label: CardStrings.call,
          busy: ListingContactActions.isBusy(ListingKind.taxi, item.id, action: ListingContactActions.actionCall),
          itemKey: callKey,
          onTap: () => ListingContactActions.call(context,
              kind: ListingKind.taxi, id: item.id, detailArguments: _detailArguments),
        ),
        CalmAction(
          kind: CalmActionKind.whatsApp,
          label: CardStrings.whatsApp,
          busy: ListingContactActions.isBusy(ListingKind.taxi, item.id, action: ListingContactActions.actionWhatsApp),
          itemKey: whatsAppKey,
          onTap: () => ListingContactActions.whatsApp(context,
              kind: ListingKind.taxi, id: item.id, detailArguments: _detailArguments),
        ),
      ];

  List<CalmAction> _enquiryRow() {
    final status = enquiryStatus;
    return [
      CalmAction(kind: CalmActionKind.call, label: CardStrings.call, onTap: onOpen),
      if (onEnquire != null)
        CalmAction(
          kind: CalmActionKind.plain,
          icon: Icons.mail_rounded,
          label: TripStrings.enquiry,
          onTap: onEnquire,
          child: status == null ? null : _statusText(status),
        ),
    ];
  }

  Widget _statusText(TripDisplayStatus status) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          TripStatusVisuals.label(status, taxi: true),
          maxLines: 1,
          style: TypeTokens.style(11.5, FontWeight.w700, color: ListingPalette.indigo.text),
        ),
      );

  List<CalmAction> _pickRow() => [
        if (onSelect != null)
          CalmAction(
            kind: CalmActionKind.primary,
            selected: selected,
            label: selected ? TripStrings.selected : TripStrings.select,
            onTap: onSelect,
          ),
        if (onBook != null)
          CalmAction(
            kind: CalmActionKind.primary,
            selected: booked,
            icon: booked ? Icons.check_rounded : Icons.event_available_rounded,
            label: booked ? TripStrings.booked : TripStrings.iBooked,
            onTap: onBook,
          ),
      ];

  (String?, String?) _fare() {
    final t = item;
    if (t.isMatch) {
      final to = t.matchedToName;
      return (BrowseItem.inr(t.matchedFare!), to != null && to.isNotEmpty ? 'to $to' : null);
    }
    if (t.localDayRate != null) return (BrowseItem.inr(t.localDayRate!), '/day local');
    return (null, null);
  }
}

class TaxiArtTile extends StatelessWidget {
  const TaxiArtTile({super.key, required this.url, required this.art, this.featured = false});

  final String? url;
  final String art;
  final bool featured;

  static const double size = 82;

  @override
  Widget build(BuildContext context) {
    final fallback = Center(child: Art3D(asset: art, size: 60, shadowBlur: 4, shadowOffset: const Offset(2, 4), shadowAlpha: 0.25));
    final src = PhotoUrl.parse(url);
    final box = DS.s(size);
    return SizedBox.square(
      dimension: box,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: DS.circular(20),
              child: ColoredBox(
                color: ListingPalette.indigo.tint,
                child: src == null
                    ? fallback
                    : CachedNetworkImage(
                        key: PhotoCircle.photoKey,
                        imageUrl: src,
                        fit: BoxFit.cover,
                        memCacheWidth: (box * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1)).round(),
                        placeholder: (_, _) => fallback,
                        errorWidget: (_, _, _) => fallback,
                      ),
              ),
            ),
          ),
          if (featured)
            Positioned(
              right: DS.s(-6),
              top: DS.s(-8),
              child: const Art3D(key: PhotoCircle.starKey, asset: ListingArt.star, size: 26, shadowBlur: 3, shadowOffset: Offset(1, 2)),
            ),
        ],
      ),
    );
  }
}

class TaxiTag extends StatelessWidget {
  const TaxiTag(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => CalmChip(label, palette: ListingPalette.indigo, textSize: 12, padding: DS.sym(h: 10, v: 4));
}

class _PlainTaxiCard extends StatelessWidget {
  const _PlainTaxiCard({
    required this.item,
    required this.lines,
    required this.chips,
    required this.price,
    required this.unit,
    required this.address,
    required this.actions,
    required this.onTap,
  });

  final TaxiBrowseItem item;
  final List<String> lines;
  final List<String> chips;
  final String? price;
  final String unit;
  final String? address;
  final List<CalmAction> actions;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sub = TypeTokens.style(12.5, FontWeight.w500, color: CalmText.secondary);
    final where = address;
    final value = price;
    final priceText = value == null
        ? Text(CardStrings.askForFare, style: TypeTokens.style(13, FontWeight.w700, color: ListingPalette.indigo.text))
        : Text.rich(
            TextSpan(
              text: value,
              style: TypeTokens.style(18, FontWeight.w700, color: ListingPalette.indigo.text, height: 1.15),
              children: [if (unit.isNotEmpty) TextSpan(text: ' $unit', style: TypeTokens.style(11.5, FontWeight.w600, color: CalmText.secondary))],
            ),
            textAlign: TextAlign.right,
          );
    return PlainCard(
      margin: DS.gapInsets(l: 18, r: 18, b: 12),
      onTap: onTap,
      semanticsLabel: item.driverName,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TaxiArtTile(url: item.displayPhotoUrl, art: TaxiVehicleIcon.assetFor(item.vehicleTypeName), featured: item.isFeatured),
              Gap.h(14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.driverName, maxLines: 2, overflow: TextOverflow.ellipsis, style: TypeTokens.style(16, FontWeight.w700, color: DesignColors.textStrong, height: 1.2)),
                    for (final l in lines) Text(l, maxLines: 2, overflow: TextOverflow.ellipsis, style: sub),
                    if (chips.isNotEmpty) ...[
                      Gap.v(6),
                      Wrap(spacing: DS.gh(6), runSpacing: DS.gv(6), children: [for (final c in chips) TaxiTag(c)]),
                    ],
                  ],
                ),
              ),
            ],
          ),
          Container(height: DS.s(1), margin: EdgeInsets.symmetric(vertical: DS.gv(10)), color: Ink3D.line),
          Wrap(
            alignment: where == null ? WrapAlignment.end : WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: DS.gh(8),
            runSpacing: DS.gv(4),
            children: [
              if (where != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Art3D(asset: ListingArt.roundPushpin, size: 18, shadowBlur: 2, shadowOffset: Offset(1, 2), shadowAlpha: 0.3),
                    Gap.h(6),
                    Flexible(child: Text(where, maxLines: 2, overflow: TextOverflow.ellipsis, style: sub)),
                  ],
                ),
              priceText,
            ],
          ),
          if (actions.isNotEmpty) ...[
            Gap.v(10),
            Row(
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0) Gap.h(10),
                  Expanded(child: TaxiActionButton(action: actions[i])),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class TaxiActionButton extends StatelessWidget {
  const TaxiActionButton({super.key, required this.action});

  final CalmAction action;

  @override
  Widget build(BuildContext context) {
    const p = ListingPalette.indigo;
    final filled = action.kind == CalmActionKind.whatsApp;
    final fg = filled ? DesignColors.onPrimary : p.text;
    final lead = action.busy
        ? SizedBox.square(dimension: DS.s(18), child: CircularProgressIndicator(strokeWidth: DS.s(2), color: fg))
        : filled
            ? WhatsAppGlyph(size: 18, color: DesignColors.onPrimary, onColor: p.g2)
            : Icon(action.icon ?? Icons.call_rounded, size: DS.s(18), color: fg);
    final height = DS.s(52);
    return Semantics(
      key: action.itemKey,
      button: true,
      enabled: action.enabled,
      child: PressScale(
        enabled: action.enabled,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: action.enabled ? action.onTap : null,
          child: Container(
            height: height,
            padding: DS.sym(h: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: filled ? null : p.button,
              gradient: filled ? p.gradient : null,
              borderRadius: BorderRadius.circular(height / 2),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [lead, Gap.h(8), Text(action.label, maxLines: 1, style: TypeTokens.style(14, FontWeight.w700, color: fg))],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class TaxiFeaturedCard extends StatelessWidget {
  const TaxiFeaturedCard({
    super.key,
    required this.item,
    required this.eyebrow,
    required this.subtitle,
    required this.chips,
    required this.onTap,
  });

  final TaxiBrowseItem item;
  final String eyebrow;
  final String subtitle;
  final List<String> chips;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PlainCard(
        margin: DS.gapInsets(l: 18, t: 12, r: 18),
        onTap: onTap,
        semanticsLabel: '$eyebrow, ${item.driverName}',
        child: Row(
          children: [
            TaxiArtTile(url: item.displayPhotoUrl, art: TaxiVehicleIcon.assetFor(item.vehicleTypeName)),
            Gap.h(14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(eyebrow, style: TypeTokens.style(11, FontWeight.w700, color: CalmText.secondary)),
                  Text(item.driverName, maxLines: 2, overflow: TextOverflow.ellipsis, style: TypeTokens.style(16, FontWeight.w700, color: DesignColors.textStrong, height: 1.2)),
                  if (subtitle.isNotEmpty) Text(subtitle, style: TypeTokens.style(12.5, FontWeight.w500, color: CalmText.secondary)),
                  if (chips.isNotEmpty) ...[
                    Gap.v(6),
                    Wrap(spacing: DS.gh(6), runSpacing: DS.gv(6), children: [for (final c in chips) TaxiTag(c)]),
                  ],
                ],
              ),
            ),
            Gap.h(6),
            Icon(Icons.chevron_right_rounded, size: DS.s(24), color: CalmText.secondary),
          ],
        ),
      );
}

class TaxiCardSkeleton extends StatelessWidget {
  const TaxiCardSkeleton({super.key, this.tone, this.plain = false});

  final ListingTone? tone;
  final bool plain;

  Widget _plain() {
    Widget bar(double h, double w) => FractionallySizedBox(
          widthFactor: w,
          child: Container(height: DS.s(h), decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(8))),
        );
    return PlainCard(
      margin: DS.gapInsets(l: 18, r: 18, b: 12),
      child: Row(
        children: [
          Container(
            width: DS.s(TaxiArtTile.size),
            height: DS.s(TaxiArtTile.size),
            decoration: BoxDecoration(color: Ink3D.line, borderRadius: DS.circular(20)),
          ),
          Gap.h(14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(12, 0.6), Gap.v(10), bar(12, 0.9), Gap.v(10), bar(12, 0.4)],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (plain) return _plain();
    final t = tone ?? ListingTone.cA;
    const white = DesignColors.onPrimary;
    Widget bar(double h, [double? w]) => Container(
          height: DS.s(h),
          width: w == null ? null : DS.s(w),
          decoration: BoxDecoration(color: white.withValues(alpha: Alpha.v28), borderRadius: DS.circular(8)),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(DS.s(14), DS.s(60), DS.s(14), DS.gv(8)),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(borderRadius: DS.br(kMealsRadius), gradient: t.gradient, boxShadow: t.glow()),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: DS.insets(l: 160, t: 20, r: 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [bar(10, 60), Gap.v(8), bar(18, 120), Gap.v(8), bar(12, 90)]),
                ),
                Gap.v(28),
                Padding(padding: DS.sym(h: 20), child: Align(alignment: Alignment.centerLeft, child: bar(26, 110))),
                Gap.v(14),
                Container(height: DS.s(46), color: white.withValues(alpha: Alpha.soft)),
              ],
            ),
          ),
          Positioned(
            left: DS.s(4),
            top: -DS.s(46),
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: white.withValues(alpha: Alpha.v24)),
              child: SizedBox(width: DS.s(132), height: DS.s(132)),
            ),
          ),
          Positioned(
            left: DS.s(18),
            top: -DS.s(34),
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: white.withValues(alpha: Alpha.v40)),
              child: SizedBox(width: DS.s(100), height: DS.s(100)),
            ),
          ),
        ],
      ),
    );
  }
}

class TaxiLegFrame extends StatelessWidget {
  const TaxiLegFrame({super.key, required this.color, required this.child, this.picked = false, this.onTap, this.semanticsLabel, this.margin});

  final Color color;
  final Widget child;
  final bool picked;
  final VoidCallback? onTap;
  final String? semanticsLabel;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) => PlainCard(
        padding: EdgeInsets.zero,
        margin: margin ?? DS.gapInsets(l: 18, r: 18),
        clip: true,
        border: picked ? ListingTone.indigo.g2 : null,
        onTap: onTap,
        semanticsLabel: semanticsLabel,
        child: DecoratedBox(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: color, width: DS.s(5)))),
          child: Padding(padding: DS.insets(l: 16, t: 12, r: 12, b: 12), child: child),
        ),
      );
}
