import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../plan_limits/item_limit_sheet.dart';
import 'photos_strings.dart';

enum PhotoAction { change, makeMain, remove }

abstract final class PhotoSheets {
  static const Key changeKey = ValueKey('photo_action_change');
  static const Key mainKey = ValueKey('photo_action_main');
  static const Key removeKey = ValueKey('photo_action_remove');

  static Future<PhotoAction?> actions(
    BuildContext context, {
    required int index,
    required bool canRemove,
  }) => Sheet3D.show<PhotoAction>(
    context,
    builder: (sheet) => Sheet3D(
      tone: ListingTone.indigo,
      title: PhotosStrings.slot(index),
      subtitle: PhotosStrings.sheetQuestion,
      showClose: false,
      artRight: true,
      padding: DS.insets(l: 18, t: 6, r: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Action(
            key: changeKey,
            art: ListingArt.camera,
            label: PhotosStrings.changePhoto,
            onTap: () => Navigator.pop(sheet, PhotoAction.change),
          ),
          if (index > 0) ...[
            Gap.v(10),
            _Action(
              key: mainKey,
              art: ListingArt.star,
              label: PhotosStrings.makeMain,
              onTap: () => Navigator.pop(sheet, PhotoAction.makeMain),
            ),
          ],
          Gap.v(10),
          _Action(
            key: removeKey,
            art: canRemove ? ListingArt.warning : ListingArt.locked,
            label: PhotosStrings.removePhoto,
            sub: canRemove ? null : PhotosStrings.needTwo,
            onTap: canRemove
                ? () => Navigator.pop(sheet, PhotoAction.remove)
                : null,
          ),
          Gap.v(16),
          WhitePillButton(
            tone: ListingTone.indigo,
            label: PhotosStrings.cancel,
            onTap: () => Navigator.pop(sheet),
          ),
          Gap.v(4),
        ],
      ),
    ),
  );

  /// True = go on and change the photos; null or false = keep them.
  static Future<bool> confirmChange(BuildContext context) async {
    final go = await Sheet3D.show<bool>(
      context,
      builder: (sheet) => PlanSheet(
        art: ListingArt.shield,
        title: PhotosStrings.warnTitle,
        body: PhotosStrings.warnBody,
        primaryLabel: PhotosStrings.warnChange,
        onPrimary: () => Navigator.pop(sheet, true),
        secondaryLabel: PhotosStrings.warnKeep,
        onSecondary: () => Navigator.pop(sheet, false),
      ),
    );
    return go == true;
  }

  static Future<bool> confirmDiscard(BuildContext context) async {
    final discard = await Sheet3D.show<bool>(
      context,
      builder: (sheet) => PlanSheet(
        art: ListingArt.shield,
        title: PhotosStrings.discardTitle,
        body: PhotosStrings.discardBody,
        primaryLabel: PhotosStrings.discardKeep,
        onPrimary: () => Navigator.pop(sheet, false),
        secondaryLabel: PhotosStrings.discardAction,
        onSecondary: () => Navigator.pop(sheet, true),
      ),
    );
    return discard == true;
  }
}

class _Action extends StatelessWidget {
  const _Action({
    super.key,
    required this.art,
    required this.label,
    required this.onTap,
    this.sub,
  });

  final String art;
  final String label;
  final String? sub;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return Tap3D(
      onTap: onTap,
      label: sub == null ? label : '$label, $sub',
      exclude: true,
      child: Opacity(
        opacity: off ? 0.55 : 1,
        child: Container(
          padding: DS.sym(h: 12, v: 10),
          decoration: BoxDecoration(
            color: DesignColors.brandTint,
            borderRadius: DS.circular(22),
            border: Border.all(color: DesignColors.brandLine, width: DS.s(1.5)),
          ),
          child: Row(
            children: [
              Container(
                width: DS.s(52),
                height: DS.s(52),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: DesignColors.surface,
                  borderRadius: DS.circular(18),
                  boxShadow: DS.shadows(const [
                    BoxShadow(
                      color: DesignColors.brandNavy18,
                      offset: Offset(1.1, 4),
                      blurRadius: 10,
                    ),
                  ]),
                ),
                child: Image.asset(
                  art,
                  width: DS.s(34),
                  height: DS.s(34),
                  fit: BoxFit.contain,
                ),
              ),
              Gap.h(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: Ink3D.text(
                        15,
                        FontWeight.w700,
                        Ink3D.title,
                        letterSpacing: 0,
                      ),
                    ),
                    if (sub != null)
                      Text(
                        sub!,
                        style: Ink3D.text(
                          12,
                          FontWeight.w400,
                          Ink3D.sub,
                          letterSpacing: 0,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
