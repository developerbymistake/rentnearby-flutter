import 'package:flutter/material.dart';
import '../../../design/design.dart';

class StayPageHeader extends StatelessWidget {
  const StayPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.showBack = true,
    this.trailing,
    this.asset = SetupAssets.hotel,
    this.animation,
    this.leadingIcon,
    this.onLeading,
    this.leadingSemantics,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final bool showBack;
  final Widget? trailing;
  final String asset;
  final Animation<double>? animation;
  final IconData? leadingIcon;
  final VoidCallback? onLeading;
  final String? leadingSemantics;

  @override
  Widget build(BuildContext context) {
    if (showBack && leadingIcon == null) {
      return PlainHeader(title: title, subtitle: subtitle, trailing: trailing, onBack: onBack);
    }
    return _noBack(context);
  }

  Widget _noBack(BuildContext context) {
    final icon = leadingIcon;
    final sub = subtitle;
    final tip = leadingSemantics ?? MaterialLocalizations.of(context).showMenuTooltip;
    return KitStatusBar(
      lightIcons: false,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: DS.insets(l: 18, t: 8, r: 18),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: HeaderButton3D.size),
            child: Row(
              children: [
                if (icon != null) ...[
                  Tooltip(
                    message: tip,
                    excludeFromSemantics: true,
                    child: Tap3D(
                      onTap: onLeading,
                      label: tip,
                      exclude: true,
                      child: Container(
                        width: HeaderButton3D.size,
                        height: HeaderButton3D.size,
                        decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.softShadow, scaled: false)),
                        child: Icon(icon, size: HeaderButton3D.art, color: DesignColors.brandNavy),
                      ),
                    ),
                  ),
                  SizedBox(width: DS.gh(12)),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(title, maxLines: 1, softWrap: false, style: Ink3D.text(28, FontWeight.w700, Ink3D.title, height: 1.2)),
                        ),
                        if (sub != null) Text(sub, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.35)),
                      ],
                    ),
                  ),
                ),
                if (trailing != null) ...[SizedBox(width: DS.gh(10)), trailing!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StayFooter extends StatelessWidget {
  const StayFooter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DesignColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(DS.radius(16))),
        boxShadow: DS.shadows(Ink3D.topEdge),
      ),
      padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(14), DS.s(18), MediaQuery.paddingOf(context).bottom + DS.s(20)),
      child: child,
    );
  }
}

class StayBusy extends StatelessWidget {
  const StayBusy({super.key, required this.message, this.art, this.progress, this.caption});

  final String message;
  final String? art;
  final double? progress;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: BusyOverlay3D(tone: ListingTone.indigo, message: message, art: art ?? SetupAssets.hotel, progress: progress, caption: caption),
    );
  }
}

class StayConfirmDialog extends StatelessWidget {
  const StayConfirmDialog({
    super.key,
    required this.title,
    required this.body,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
    this.destructive = false,
    this.art,
  });

  final String title;
  final String body;
  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;
  final bool destructive;
  final String? art;

  @override
  Widget build(BuildContext context) {
    return Dialog3D(
      tone: ListingTone.indigo,
      art: art ?? ListingArt.clipboard,
      artInside: true,
      title: title,
      body: body,
      primaryLabel: confirmLabel,
      onPrimary: onConfirm,
      primaryDanger: destructive,
      secondaryLabel: cancelLabel,
      onSecondary: onCancel,
      familyCorner: true,
      tight: true,
      titleSize: 18,
    );
  }
}
