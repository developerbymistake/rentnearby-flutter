import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../config/app_frame.dart';
import '../config/app_routes.dart';
import '../controllers/auth_controller.dart';
import '../controllers/notification_controller.dart';
import '../design/design.dart';
import '../config/tab_shell.dart';
import '../features/trip/widgets/hub/hub_tokens.dart';
import '../features/trip/enquiries/my_enquiry_count_controller.dart';

double _u(double v) => DS.s(v, scaled: false);

class TabHeaderIcons extends StatelessWidget {
  const TabHeaderIcons({super.key, this.onSettings, this.settingsOnly = false, this.eyePill, this.onDark = false, this.bellOnly = false, this.hideEnquiries = false});

  /// Keeps Chats, drops only the Enquiries button (Home).
  final bool hideEnquiries;

  /// No Chats and no Enquiries button (the second traveller tab).
  final bool bellOnly;

  static const Key settingsKey = ValueKey('tab_header_settings');
  static const Key chatsKey = ValueKey('tab_header_chats');
  static Color get gearTint => ListingPalette.coral.g1;

  final VoidCallback? onSettings;
  final bool settingsOnly;
  final bool onDark;

  /// Optional pill left of the gear (own profile P1: the profile views count).
  final Widget? eyePill;

  static RxInt? _count<T extends GetxController>(RxInt Function(T) read) =>
      Get.isRegistered<T>() ? read(Get.find<T>()) : null;

  static int Function()? _read(RxInt? rx) => rx == null ? null : () => rx.value;

  Widget _chats() => Padding(
        padding: EdgeInsets.only(left: _u(10)),
        child: _TabHeaderIcon(
          key: chatsKey,
          onDark: onDark,
          asset: ListingArt.speechBalloon,
          label: 'Chats',
          unread: TabShell.chatUnread,
          onTap: () => Get.toNamed(AppRoutes.chatsList),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final settings = onSettings;
    if (settingsOnly && settings != null) {
      final gear = _TabHeaderIcon(key: settingsKey, asset: ListingArt.settingsGear, label: 'Settings', unread: null, onTap: settings, onDark: onDark);
      final pill = eyePill;
      return Padding(
        padding: EdgeInsets.only(bottom: _u(2)),
        child: pill == null ? gear : Row(mainAxisSize: MainAxisSize.min, children: [pill, SizedBox(width: _u(10)), gear]),
      );
    }
    return Padding(
      padding: EdgeInsets.only(bottom: _u(2)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TabHeaderIcon(
            onDark: onDark,
            asset: ListingArt.bell,
            label: 'Notifications',
            unread: _read(_count<NotificationController>((c) => c.unreadCount)),
            onTap: () => Get.toNamed(AppRoutes.notifications),
          ),
          if (!bellOnly)
            Get.isRegistered<AuthController>() ? Obx(() => TabShell.chatsTabShown ? const SizedBox.shrink() : _chats()) : _chats(),
          if (!bellOnly && !hideEnquiries && Get.isRegistered<AuthController>())
            Obx(() {
              final auth = Get.find<AuthController>();
              if (auth.shellKind.value != ShellKind.seeker || !auth.canUseTravellerFeatures) return const SizedBox.shrink();
              return Padding(
                padding: EdgeInsets.only(left: _u(10)),
                child: _TabHeaderIcon(
                  onDark: onDark,
                  asset: ListingArt.clipboard,
                  label: 'Enquiries',
                  unread: _read(_count<MyEnquiryCountController>((c) => c.offers)),
                  onTap: () => Get.toNamed(AppRoutes.myEnquiries),
                ),
              );
            }),
          if (onSettings != null)
            Padding(
              padding: EdgeInsets.only(left: _u(10)),
              child: _TabHeaderIcon(key: settingsKey, asset: ListingArt.gear, label: 'Settings', unread: null, onTap: onSettings!, tint: gearTint, onDark: onDark),
            ),
        ],
      ),
    );
  }
}

class _TabHeaderIcon extends StatelessWidget {
  const _TabHeaderIcon({super.key, required this.asset, required this.label, required this.unread, required this.onTap, this.tint, this.onDark = false});

  final bool onDark;
  final String asset;
  final String label;
  final int Function()? unread;
  final VoidCallback onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final count = unread;
    return RoundIconButton3D(
      asset: asset,
      semanticsLabel: label,
      scaled: false,
      tint: tint,
      onDark: onDark,
      onTap: onTap,
      badge: count == null
          ? null
          : IgnorePointer(
              child: Obx(() {
                final n = count();
                if (n <= 0) return const SizedBox.shrink();
                return RoundIconButton3D.count(n > 99 ? '99+' : '$n', scaled: false);
              }),
            ),
    );
  }
}

class TabHeader extends StatelessWidget {
  const TabHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    this.onSettings,
    this.settingsOnly = false,
    this.eyePill,
    this.bellOnly = false,
    this.hideEnquiries = false,
    this.subtitleChild,
    this.onDark = false,
  }) : assert(subtitle == null || subtitleChild == null);

  final String title;
  final String? subtitle;

  final bool onDark;

  /// A widget in the subtitle place (instead of the [subtitle] line).
  final Widget? subtitleChild;
  final Color color;
  final VoidCallback? onSettings;
  final bool settingsOnly;
  final Widget? eyePill;
  final bool bellOnly;
  final bool hideEnquiries;

  static TextStyle get subtitleStyle => Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0, scaled: false);

  @override
  Widget build(BuildContext context) {
    final lineStyle = onDark ? subtitleStyle.copyWith(color: BlueHeaderLook.line) : subtitleStyle;
    return ColoredBox(
      color: color,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
        child: Padding(
          padding: EdgeInsets.fromLTRB(_u(18), _u(10), _u(18), _u(14)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(title, maxLines: 1, style: Ink3D.text(28, FontWeight.w700, onDark ? Colors.white : Ink3D.title, height: 1.25, scaled: false)),
                      ),
                    ),
                    if (subtitle case final line?)
                      Padding(
                        padding: EdgeInsets.only(top: _u(3)),
                        child: Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: lineStyle),
                      )
                    else if (subtitleChild case final slot?)
                      Padding(
                        padding: EdgeInsets.only(top: _u(3)),
                        child: DefaultTextStyle.merge(style: lineStyle, maxLines: 1, overflow: TextOverflow.ellipsis, child: slot),
                      ),
                  ],
                ),
              ),
              SizedBox(width: _u(10)),
              TabHeaderIcons(onSettings: onSettings, settingsOnly: settingsOnly, eyePill: eyePill, onDark: onDark, bellOnly: bellOnly, hideEnquiries: hideEnquiries),
            ],
          ),
        ),
      ),
    );
  }
}

class TabHeaderFrame extends StatelessWidget {
  const TabHeaderFrame({
    super.key,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.child,
    this.onSettings,
    this.settingsOnly = false,
    this.eyePill,
    this.subtitleChild,
    this.hideEnquiries = false,
  }) : assert(subtitle == null || subtitleChild == null);

  final String title;
  final String? subtitle;
  final Widget? subtitleChild;
  final Color color;
  final Widget child;
  final VoidCallback? onSettings;
  final bool settingsOnly;
  final Widget? eyePill;
  final bool hideEnquiries;

  @override
  Widget build(BuildContext context) {
    return KitStatusBar(
      lightIcons: false,
      child: Column(
        children: [
          TabHeader(
            title: title,
            subtitle: subtitle,
            subtitleChild: subtitleChild,
            color: color,
            onSettings: onSettings,
            settingsOnly: settingsOnly,
            eyePill: eyePill,
            hideEnquiries: hideEnquiries,
          ),
          Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
        ],
      ),
    );
  }
}

/// Home and the 2nd tab ONLY: pinned deep blue header, page as a rounded sheet on the Trips-tab gradient.
class BlueTabFrame extends StatelessWidget {
  const BlueTabFrame(
      {super.key,
    this.title, required this.child, this.subtitle, this.subtitleChild, this.headerBottom,
    this.searchRow,
    this.overlap, this.onSettings, this.bellOnly = false, this.hideEnquiries = false})
      : assert(subtitle == null || subtitleChild == null),
       assert(title != null || searchRow != null);

  static const Key headerKey = ValueKey('blue_header');
  static const Key sheetKey = ValueKey('blue_sheet');

  /// Room under the overlapping card so the sheet does not cut its shadow.
  static double get _overlapShadow => DS.s(14);

  /// Null only with [searchRow], which takes the place of the title line.
  final String? title;
  final String? subtitle;
  final Widget? subtitleChild;

  final Widget? headerBottom;

  /// Home: this search field and the bell on ONE row instead of the title line and [headerBottom].
  final Widget? searchRow;

  /// A card that sits half on the blue header and half on the sheet.
  final Widget? overlap;
  final VoidCallback? onSettings;
  final bool bellOnly;
  final bool hideEnquiries;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = DS.s(BlueHeaderLook.sheetRadius);
    return KitStatusBar(
      lightIcons: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            key: headerKey,
            clipBehavior: Clip.none,
            fit: StackFit.passthrough,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                bottom: overlap == null ? -radius : 0,
                child: const DecoratedBox(
                  decoration: BoxDecoration(gradient: BlueHeaderLook.base),
                  child: DecoratedBox(decoration: BoxDecoration(gradient: BlueHeaderLook.glow)),
                ),
              ),
              if (overlap != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: DS.s(40) + _overlapShadow,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: HubTokens.pageGradient.colors.first, borderRadius: BorderRadius.vertical(top: Radius.circular(radius))),
                  ),
                ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (searchRow case final row?)
                    Padding(
                      padding: EdgeInsets.only(
                        top: MediaQuery.paddingOf(context).top,
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: _u(10),
                          right: _u(18),
                          bottom: DS.gv(20),
                        ),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: AppFrame.tabletMaxWidth,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(child: row),
                                SizedBox(width: _u(10)),
                                const TabHeaderIcons(
                                  onDark: true,
                                  bellOnly: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  else ...[
                    TabHeader(
                      title: title!,
                      subtitle: subtitle, subtitleChild: subtitleChild, color: Colors.transparent, onSettings: onSettings, onDark: true, bellOnly: bellOnly, hideEnquiries: hideEnquiries),
                  ?headerBottom,
                  ],
                  if (overlap case final card?) Padding(padding: EdgeInsets.only(bottom: _overlapShadow), child: card),
                ],
              ),
            ],
          ),
          Expanded(
            child: ClipRRect(
              key: sheetKey,
              borderRadius: BorderRadius.vertical(top: Radius.circular(overlap == null ? radius : 0)),
              child: DecoratedBox(
                decoration: const BoxDecoration(gradient: HubTokens.pageGradient),
                child: Material(type: MaterialType.transparency, child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
