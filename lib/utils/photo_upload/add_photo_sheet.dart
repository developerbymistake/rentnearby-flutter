import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../design/design.dart';
import 'photo_pick_strings.dart';

/// The one "Add Photo" sheet: it only asks for the source. Null = cancelled or dismissed.
abstract final class AddPhotoSheet {
  static Future<ImageSource?> show(BuildContext context, {String title = PhotoPickStrings.sheetTitle}) => Sheet3D.show<ImageSource>(
        context,
        builder: (sheetCtx) => Sheet3D(
          tone: ListingTone.indigo,
          title: title,
          subtitle: PhotoPickStrings.sheetSubtitle,
          showClose: false,
          // Without art this only draws the grab handle.
          artRight: true,
          padding: DS.insets(l: 18, t: 6, r: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _SourceTile(art: ListingArt.camera, label: PhotoPickStrings.cameraTitle, onTap: () => Navigator.pop(sheetCtx, ImageSource.camera)),
                    ),
                    Gap.h(14),
                    Expanded(
                      child: _SourceTile(art: ListingArt.framedPicture, label: PhotoPickStrings.galleryTitle, onTap: () => Navigator.pop(sheetCtx, ImageSource.gallery)),
                    ),
                  ],
                ),
              ),
              Gap.v(16),
              WhitePillButton(tone: ListingTone.indigo, label: PhotoPickStrings.cancel, onTap: () => Navigator.pop(sheetCtx)),
              Gap.v(4),
            ],
          ),
        ),
      );
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({required this.art, required this.label, required this.onTap});

  final String art;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: label,
        exclude: true,
        child: Container(
          padding: DS.insets(l: 10, t: 20, r: 10, b: 18),
          decoration: BoxDecoration(
            color: DesignColors.brandTint,
            borderRadius: DS.circular(28),
            border: Border.all(color: DesignColors.brandLine, width: DS.s(1.5)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: DS.s(84),
                height: DS.s(84),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: DesignColors.surface,
                  borderRadius: DS.circular(28),
                  boxShadow: DS.shadows(const [BoxShadow(color: DesignColors.brandNavy18, offset: Offset(1.1, 6), blurRadius: 14)]),
                ),
                child: Image.asset(art, width: DS.s(54), height: DS.s(54), fit: BoxFit.contain),
              ),
              Gap.v(14),
              Text(label, textAlign: TextAlign.center, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, height: 1.3, letterSpacing: 0)),
            ],
          ),
        ),
      );
}
