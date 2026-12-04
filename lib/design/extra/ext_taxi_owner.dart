import 'package:flutter/material.dart';
import 'package:bakhli/design/tokens/design_colors.dart';

import '../tokens/card_tokens.dart';
import '../tokens/design_scale.dart';
import '../tokens/listing_palette.dart';
import 'art_3d.dart';
import 'dialog_3d.dart';
import 'pill_buttons_3d.dart';
import 'toast_3d.dart';

abstract final class TaxiOwnerLook {
  static const BorderRadius card = CardRadius.hero;
  static const Color lockHalo = Color(0x2EFFFFFF);
  static const Color band = Color(0x1C000000);
  static const Color panel = Color(0x2EFFFFFF);
  static const Color faint = Color(0x1AFFFFFF);
  static const Color soft = Color(0x38FFFFFF);
  static const Color glass = Color(0x24000000);
  static const Color cream = Color(0xFFFFF4DE);
  static const Color creamText = Color(0xFF5A3A00);
  static const Color redPill = Color(0xFFB0222C);
  static const Color live = Color(0xFF2E7D32);
  static const Color off = Color(0xFF767676);
  static const Color review = Color(0xFFB86E00);
  static const Color rejected = Color(0xFFD93A3A);
  static const Color info = DesignColors.brandNavy;
  static const Color urgent = Color(0xFFFFD27A);
  static const Color urgentText = Color(0xFF7A4A00);
  static const Color divider = Color(0x40FFFFFF);
  static const List<BoxShadow> btn = [BoxShadow(color: Color(0x33000000), offset: Offset(3, 6), blurRadius: 10)];
  static const List<BoxShadow> bar = [BoxShadow(color: Color(0x599E9E9E), offset: Offset(0, -2), blurRadius: 16)];
}

class TaxiRouteCard3D extends StatelessWidget {
  const TaxiRouteCard3D({
    super.key,
    required this.tone,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.onEdit,
    required this.onRemove,
    this.note,
    this.noteOk = true,
  });

  final ListingTone tone;
  final String tag;
  final String title;
  final String subtitle;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final String? note;
  final bool noteOk;

  Widget _note(String text) {
    final fg = noteOk ? TaxiOwnerLook.live : TaxiOwnerLook.review;
    return Padding(
      padding: EdgeInsets.only(top: DS.s(6)),
      child: Row(
        children: [
          Icon(noteOk ? Icons.check_rounded : Icons.error_outline_rounded, size: DS.s(15), color: fg),
          SizedBox(width: DS.s(4)),
          Flexible(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(11.5, FontWeight.w700, fg, letterSpacing: 0))),
        ],
      ),
    );
  }

  Widget _round(IconData icon, String tip, VoidCallback onTap) => Tooltip(
        message: tip,
        excludeFromSemantics: true,
        child: Tap3D(
          onTap: onTap,
          label: tip,
          exclude: true,
          child: SizedBox(
            width: DS.s(48),
            height: DS.s(48),
            child: Center(
              child: Container(
                width: DS.s(42),
                height: DS.s(42),
                decoration: BoxDecoration(color: tone.tint, shape: BoxShape.circle),
                child: Icon(icon, size: DS.s(20), color: tone.text),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        margin: EdgeInsets.fromLTRB(DS.s(18), DS.s(12), DS.s(18), 0),
        padding: EdgeInsets.fromLTRB(DS.s(16), DS.s(10), DS.s(8), DS.s(14)),
        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.circular(24), boxShadow: DS.shadows(Ink3D.softShadow)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (tag.isNotEmpty) Text(tag.toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(10.5, FontWeight.w700, tone.text, letterSpacing: 0.7)),
            Row(
              children: [
                Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(16, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0))),
                _round(Icons.edit_rounded, 'Edit route', onEdit),
                _round(Icons.close_rounded, 'Remove route', onRemove),
              ],
            ),
            Text(subtitle, style: Ink3D.text(12.5, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
            if (note case final n?) _note(n),
          ],
        ),
      );
}

class TaxiPlateTile extends StatelessWidget {
  const TaxiPlateTile({super.key, required this.tone, required this.photo, required this.onRemove, this.label = 'Plate', this.verified = false});

  final ListingTone tone;
  final Widget photo;
  final VoidCallback? onRemove;
  final String label;
  final bool verified;

  @override
  Widget build(BuildContext context) => Stack(
        children: [
          Positioned.fill(child: ClipRRect(borderRadius: DS.circular(18), child: photo)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: DS.sym(v: 4),
              decoration: BoxDecoration(gradient: tone.gradient, borderRadius: DS.br(const BorderRadius.vertical(bottom: Radius.circular(18)))),
              child: Text(label, textAlign: TextAlign.center, maxLines: 1, style: Ink3D.text(11, FontWeight.w700, Colors.white)),
            ),
          ),
          if (!verified)
            Positioned(
            top: 0,
            right: 0,
            child: Tooltip(
              message: 'Remove photo',
              excludeFromSemantics: true,
              child: Tap3D(
                onTap: onRemove,
                label: 'Remove photo',
                exclude: true,
                child: Padding(
                  padding: DS.all(4),
                  child: Container(
                    width: DS.s(26),
                    height: DS.s(26),
                    decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: DS.shadows(TaxiOwnerLook.btn)),
                    child: Icon(Icons.close_rounded, size: DS.s(16), color: Form3D.error),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

class TaxiAddPhotoTile extends StatelessWidget {
  const TaxiAddPhotoTile({super.key, required this.tone, required this.onTap, this.error = false, this.label = 'Add'});

  final ListingTone tone;
  final VoidCallback? onTap;
  final bool error;
  final String label;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: '$label photo',
        exclude: true,
        child: Container(
          decoration: BoxDecoration(
            color: error ? Form3D.fillError : tone.tint,
            borderRadius: DS.circular(18),
            border: Border.all(color: error ? Form3D.error : tone.g1, width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(ListingArt.camera, width: DS.s(40), height: DS.s(40)),
              SizedBox(height: DS.s(4)),
              Text(label, maxLines: 1, style: Ink3D.text(12, FontWeight.w700, error ? Form3D.errorText : tone.text)),
            ],
          ),
        ),
      );
}

class TaxiPayBar extends StatelessWidget {
  const TaxiPayBar({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(DS.s(16), DS.s(12), DS.s(16), DS.s(14) + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(color: Colors.white, borderRadius: DS.br(const BorderRadius.vertical(top: Radius.circular(24))), boxShadow: DS.shadows(const [BoxShadow(color: Color(0x1F1E3A8A), offset: Offset(0, -4), blurRadius: 16)])),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ToastDock(),
            Row(
              children: [
                Image.asset(ListingArt.moneyBag, width: DS.s(34), height: DS.s(34)),
                Gap.h(10),
                Expanded(child: Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w600, Ink3D.body, height: 1.4, letterSpacing: 0))),
              ],
            ),
          ],
        ),
      );
}

Future<bool?> showTaxiOwnerDialog(
  BuildContext context, {
  required String art,
  required String title,
  required String body,
  required String cancelLabel,
  required String confirmLabel,
  bool destructive = false,
  bool barrierDismissible = true,
}) {
  return Dialog3D.show<bool>(
    context,
    barrierDismissible: barrierDismissible,
    builder: (ctx) => Dialog3D(
      tone: ListingTone.indigo,
      art: art,
      title: title,
      body: body,
      secondaryLabel: cancelLabel,
      onSecondary: () => Navigator.of(ctx).pop(false),
      primaryLabel: confirmLabel,
      primaryDanger: destructive,
      tight: true,
      familyCorner: true,
      onPrimary: () => Navigator.of(ctx).pop(true),
    ),
  );
}
