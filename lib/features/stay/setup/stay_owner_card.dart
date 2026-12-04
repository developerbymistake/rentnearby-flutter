import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../design/design.dart';
import '../../../design/extra/ext_stay_owner.dart';
import '../../../models/browse_item.dart';
import '../../trip/trip_strings.dart';
import '../enquiries/stay_enquiry_strings.dart';
import '../models/stay_owner_model.dart';

const double _priceFont = 12.5;
const double _fixFont = 14;

class StayOwnerCard extends StatelessWidget {
  final StayOwnerModel stay;
  final ValueChanged<bool>? onAcceptingChanged;
  final ValueChanged<StayRoomModel>? onEditPrice;
  final VoidCallback? onPreview;
  final VoidCallback? onShare;
  final VoidCallback? onDelete;
  final VoidCallback? onReportsTap;
  final VoidCallback? onOpenSetup;
  final VoidCallback? onEnquiries;
  final RxInt? enquiryNewCount;

  const StayOwnerCard({
    super.key,
    required this.stay,
    this.onAcceptingChanged,
    this.onEditPrice,
    this.onPreview,
    this.onShare,
    this.onDelete,
    this.onReportsTap,
    this.onOpenSetup,
    this.onEnquiries,
    this.enquiryNewCount,
  });

  static final _tone = ListingTone.indigo;

  @override
  Widget build(BuildContext context) {
    final photo = stay.photos.isNotEmpty && stay.photos.first.url.isNotEmpty ? stay.photos.first.url : null;
    final (String label, Color color) = _status();
    final price = stay.minPricePerNight;
    final age = _timeAgo(stay.createdAt);
    return PlainCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: DS.s(150),
            child: Stack(
              fit: StackFit.expand,
              children: [
                photo == null
                    ? _noPhoto()
                    : CachedNetworkImage(imageUrl: photo, fit: BoxFit.cover, placeholder: (_, _) => _noPhoto(), errorWidget: (_, _, _) => _noPhoto()),
                Positioned(left: DS.s(14), top: DS.s(12), right: DS.s(14), child: Align(alignment: Alignment.centerLeft, child: _badge(label, color))),
              ],
            ),
          ),
          Padding(
            padding: DS.insets(l: 16, t: 14, r: 16, b: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(stay.name ?? 'My Stay', maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(20, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0)),
                Padding(
                  padding: DS.gapInsets(t: 2),
                  child: Text(
                    [age, if (price != null) 'From ${BrowseItem.inr(price)}/night'].join(' · '),
                    style: Ink3D.text(12.5, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.45),
                  ),
                ),
                Gap.v(8),
                Text('LOCALITY', style: Ink3D.text(11, FontWeight.w600, Ink3D.grey, letterSpacing: 0.6)),
                Text(stay.locality, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13.5, FontWeight.w700, Ink3D.title, height: 1.35, letterSpacing: 0)),
              ],
            ),
          ),
          for (final r in stay.rooms) _line(_roomRow(r)),
          if (stay.pendingReportCount > 0) _reportRow(),
          ?_statusRow(),
          if (onEnquiries != null && !stay.isDraft) _enquiriesRow(),
          if (onPreview != null || onShare != null || onDelete != null) _line(_actions()),
        ],
      ),
    );
  }

  static Widget _noPhoto() => DecoratedBox(
        decoration: BoxDecoration(gradient: _tone.gradient),
        child: Center(child: ExcludeSemantics(child: Art3D(asset: ListingArt.sunrise, size: 96))),
      );

  Widget _badge(String label, Color color) => DecoratedBox(
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(14), boxShadow: ApprovedShadows.white),
        child: Padding(
          padding: DS.insets(l: 10, t: 5, r: 12, b: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: DS.s(8), height: DS.s(8), decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
              Gap.h(6),
              Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w700, Ink3D.title))),
            ],
          ),
        ),
      );

  (String, Color) _status() => switch (stay.status) {
    StayStatus.approved when stay.acceptingGuests => ('LIVE', StayOwnerInk.live),
    StayStatus.approved => ('PAUSED', StayOwnerInk.paused),
    StayStatus.pendingReview => ('UNDER REVIEW', StayOwnerInk.review),
    StayStatus.rejected => ('REJECTED', StayOwnerInk.rejected),
    _ => ('DRAFT', StayOwnerInk.paused),
  };

  Widget _line(Widget child) => DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Ink3D.line))),
        child: child,
      );

  Widget _row({required String art, required Widget body, Widget? trailing, Widget? below, VoidCallback? onTap, String? semanticsLabel}) {
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: DS.s(56)),
      child: Padding(
        padding: DS.sym(h: 16, v: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(child: Art3D(asset: art, size: 30)),
                Gap.h(12),
                Expanded(child: body),
                if (trailing != null) ...[Gap.h(8), trailing],
              ],
            ),
            if (below != null) ...[Gap.v(10), below],
          ],
        ),
      ),
    );
    if (onTap == null) return _line(content);
    return _line(
      Semantics(
        button: true,
        label: semanticsLabel,
        child: PressScale(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: content)),
      ),
    );
  }

  static Widget _rowText(String text, {Color color = Ink3D.title, FontWeight weight = FontWeight.w600}) =>
      Text(text, style: Ink3D.text(13, weight, color, height: 1.35, letterSpacing: 0));

  Widget _chevron([Color color = Ink3D.title]) => Icon(Icons.chevron_right_rounded, size: DS.s(22), color: color);

  Widget? _statusRow() {
    if (stay.isApproved) {
      return _row(
        art: ListingArt.key,
        body: _rowText('Accepting guests'),
        trailing: Switch3D(tone: _tone, value: stay.acceptingGuests, onChanged: onAcceptingChanged, semanticsLabel: 'Accepting guests'),
      );
    }
    if (stay.isPendingReview) return _row(art: ListingArt.calendar, body: _rowText('Under review · We will notify you'));
    Widget fix(String label) => GradientPillButton(tone: _tone, label: label, height: 48, fontSize: _fixFont, onTap: onOpenSetup);
    if (stay.isRejected) {
      final reason = stay.rejectedReason;
      return _row(
        art: ListingArt.warning,
        body: _rowText(reason != null && reason.isNotEmpty ? 'Rejected: $reason' : 'Rejected'),
        below: fix('Fix and resubmit'),
      );
    }
    if (stay.isDraft) {
      return _row(art: ListingArt.clipboard, body: _rowText('Setup not finished'), below: fix('Continue setup'));
    }
    return null;
  }

  Widget _reportRow() {
    final count = stay.pendingReportCount;
    final text = '$count report${count == 1 ? '' : 's'} on this stay';
    return _row(
      art: ListingArt.warning,
      body: _rowText(text, color: StayOwnerInk.newBadge),
      trailing: _chevron(StayOwnerInk.newBadge),
      onTap: onReportsTap,
    );
  }

  Widget _roomRow(StayRoomModel r) {
    final canEdit = onEditPrice != null && !stay.isPendingReview;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: DS.s(52)),
      child: Padding(
        padding: DS.sym(h: 16, v: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${r.label} · ${BrowseItem.inr(r.pricePerNight)} / night',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Ink3D.text(13, FontWeight.w600, Ink3D.title, height: 1.3, letterSpacing: 0),
              ),
            ),
            if (canEdit) ...[
              Gap.h(8),
              WhitePillButton(tone: _tone, label: 'Edit price', height: 40, fontSize: _priceFont, expand: false, onTap: () => onEditPrice!(r)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _enquiriesRow() => _row(
        art: ListingArt.speechBalloon,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(TripStrings.enquiries, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w700, Ink3D.title)),
            Text(StayEnquiryStrings.rowSubtitle, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(11.5, FontWeight.w400, Ink3D.sub)),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (enquiryNewCount != null)
              Obx(() {
                final n = enquiryNewCount!.value;
                if (n <= 0) return const SizedBox.shrink();
                return Container(
                  padding: DS.sym(h: 10, v: 3),
                  decoration: BoxDecoration(color: StayOwnerInk.danger, borderRadius: DS.circular(12)),
                  child: Text(TripStrings.newCount(n), maxLines: 1, style: Ink3D.text(11, FontWeight.w700, DesignColors.onPrimary)),
                );
              }),
            _chevron(),
          ],
        ),
        onTap: onEnquiries,
        semanticsLabel: TripStrings.enquiries,
      );

  Widget _actions() {
    Widget cell(IconData icon, String label, VoidCallback onTap, {bool danger = false}) {
      final color = danger ? Form3D.errorText : DesignColors.brandNavy;
      return Expanded(
        child: Tap3D(
          onTap: onTap,
          label: label,
          exclude: true,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: DS.s(60)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: DS.s(22), color: color),
                Gap.v(4),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w700, color, letterSpacing: 0)),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: DS.sym(v: 4),
      child: Row(
        children: [
          if (onPreview != null) cell(Icons.visibility_outlined, 'View', onPreview!),
          if (onShare != null) cell(Icons.ios_share_rounded, 'Share', onShare!),
          if (onDelete != null) cell(Icons.close_rounded, 'Delete', onDelete!, danger: true),
        ],
      ),
    );
  }

  static String _timeAgo(DateTime dt) {
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}w ago';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo ago';
    return '${(diff.inDays / 365).floor()}y ago';
  }
}
