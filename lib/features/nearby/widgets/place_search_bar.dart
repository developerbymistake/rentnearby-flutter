import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../controllers/location_controller.dart';
import '../../../design/design.dart';
import '../controllers/nearby_centre_controller.dart';
import '../nearby_strings.dart';

class PlaceSearchBar extends StatelessWidget {
  const PlaceSearchBar({super.key, this.controller, this.compact = false, this.margin = EdgeInsets.zero});

  final NearbyCentreController? controller;
  final bool compact;
  final EdgeInsets margin;

  static void clear(NearbyCentreController c) {
    c.clearPin();
    final loc = Get.isRegistered<LocationController>() ? Get.find<LocationController>() : null;
    if (loc != null && loc.searchPinOverride.value != null) loc.endSearchOverride();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller ?? NearbyCentreController.to;
    return Obx(() {
      c.centreVersion.value;
      final loc = Get.isRegistered<LocationController>() ? Get.find<LocationController>() : null;
      final label = c.hasPin ? c.pinLabel : null;
      return PlaceSearchBarView(
        label: label,
        compact: compact,
        margin: margin,
        busy: loc?.searchResolving.value ?? false,
        onTap: () => c.pickPlace(context),
        onClear: () => clear(c),
      );
    });
  }
}

class PlaceSearchBarView extends StatelessWidget {
  const PlaceSearchBarView({
    super.key,
    required this.onTap,
    this.onClear,
    this.label,
    this.caption,
    this.hint,
    this.art,
    this.clearLabel,
    this.compact = false,
    this.busy = false,
    this.margin = EdgeInsets.zero,
    this.flat = false,
    this.error,
    this.isRequired = false,
  });

  final bool isRequired;
  final bool flat;
  final String? error;
  final String? label;
  final String? caption;
  final String? hint;
  final String? art;
  final String? clearLabel;
  final bool compact;
  final bool busy;
  final EdgeInsets margin;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  static Widget _grow(bool on, Widget child) => on ? IntrinsicHeight(child: child) : child;

  @override
  Widget build(BuildContext context) {
    final has = label != null && label!.isNotEmpty;
    final height = DS.s(compact ? KitMetrics.touch : 56.0);
    final hintText = hint ?? NearbyStrings.searchPlaceHint;
    final cap = caption;
    final err = error != null && error!.trim().isNotEmpty ? error!.trim() : null;
    final valueText = Text(
      has ? label! : hintText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Ink3D.text(15, has ? FontWeight.w600 : FontWeight.w400, has ? Ink3D.body : Ink3D.hint, letterSpacing: 0, height: cap == null ? null : 1.15),
    );
    return Padding(
      padding: margin,
      child: Container(
        height: cap == null ? height : null,
        constraints: cap == null ? null : BoxConstraints(minHeight: height),
        decoration: flat ? null : BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(38), boxShadow: DS.shadows(ShadowTokens.elev2)),
        child: _grow(
          cap != null,
          Row(
            crossAxisAlignment: cap == null ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  liveRegion: err != null,
                  label: [cap == null ? (has ? label : hintText) : '$cap, ${has ? label : hintText}', ?err].join('. '),
                  child: InkWell(
                    borderRadius: DS.circular(38),
                    onTap: busy ? null : onTap,
                    child: Padding(
                      padding: EdgeInsets.only(left: DS.s(8)),
                      child: Row(
                        children: [
                          ExcludeSemantics(child: Art3D(asset: art ?? TravelIcon.search, size: compact ? 30 : 36, shadowBlur: 3, shadowOffset: const Offset(2, 3), shadowAlpha: 0.25)),
                          Gap.h(10),
                          Expanded(
                            child: ExcludeSemantics(
                              child: cap == null
                                  ? valueText
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text.rich(
                                          TextSpan(text: cap, children: [if (isRequired) const TextSpan(text: ' *', style: TextStyle(color: DesignColors.error))]),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Ink3D.text(11, FontWeight.w400, Ink3D.hint, letterSpacing: 0, height: 1.15),
                                        ),
                                        valueText,
                                        if (err != null) Text(err, maxLines: 2, overflow: TextOverflow.ellipsis, style: FieldMessage.errorStyle),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (busy)
                Padding(padding: DS.sym(h: 14), child: const KitDots(color: DesignColors.primary, size: 6))
              else if (has && onClear != null)
                Center(
                  child: Semantics(
                    button: true,
                    label: clearLabel ?? NearbyStrings.backToMyLocation,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onClear,
                      child: SizedBox(
                        width: DS.s(KitMetrics.touch),
                        height: DS.s(KitMetrics.touch),
                        child: Center(
                          child: Container(
                            width: DS.s(22),
                            height: DS.s(22),
                            decoration: const BoxDecoration(color: DesignColors.error, shape: BoxShape.circle),
                            child: Icon(Icons.close_rounded, size: DS.s(14), color: DesignColors.onPrimary),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                SizedBox(width: DS.s(14)),
            ],
          ),
        ),
      ),
    );
  }
}
