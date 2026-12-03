import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/extra/ext_buddy.dart';
import '../../friends/find/scan_to_add.dart';
import '../buddy_strings.dart';

class UsernameQrSheet extends StatelessWidget {
  const UsernameQrSheet({super.key, required this.username, required this.name, this.links = true});

  /// "Scan a QR" and "Find by username" under the QR (the Friends page only).
  final bool links;

  final String username;
  final String name;

  static const double _closeFont = 17;
  static const Key scanKey = ValueKey('username_qr_scan');
  static const Key findKey = ValueKey('username_qr_find');

  static Future<void> show(BuildContext context, {required String username, required String name, bool links = true}) =>
      // Above the tab bar, not inside the tab.
      SheetFrame.show<void>(context, useRootNavigator: true, builder: (_) => UsernameQrSheet(username: username, name: name, links: links));

  // The sheet closes first; the scan or the username sheet then opens from the page below.
  static void _then(BuildContext context, Future<void> Function(BuildContext c) run) {
    final host = Navigator.of(context).context;
    Navigator.of(context).pop();
    run(host);
  }

  @override
  Widget build(BuildContext context) {
    final fullName = name.trim();
    return Sheet3D(
      tone: BuddyInk.tone,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (links)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: DS.gh(18),
            children: [
              TextLink(key: scanKey, label: BuddyStrings.scanQr, onTap: () => _then(context, (c) => const ScanToAdd().start(c))),
              TextLink(key: findKey, label: BuddyStrings.findByUsername, onTap: () => _then(context, (c) => const ScanToAdd().findByUsername(c))),
            ],
          ),
          if (links) Gap.v(8),
          Center(
            child: SizedBox(
              width: DS.s(160),
              child: GradientPillButton(tone: BuddyInk.tone, label: BuddyStrings.close, fontSize: _closeFont, onTap: () => Navigator.of(context).pop()),
            ),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _card(fullName),
          Gap.v(14),
          Text(BuddyStrings.qrSubtitle, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w400, Ink3D.copy, height: 1.45, letterSpacing: 0)),
          Gap.v(6),
        ],
      ),
    );
  }

  /// The approved card: initial on top, name and username on deep blue, a large white QR.
  Widget _card(String fullName) {
    final initial = BuddyStrings.initialOf(name);
    final face = DS.s(62);
    final overlap = face / 2;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Container(
          width: double.infinity,
          margin: EdgeInsets.only(top: overlap),
          padding: DS.insets(l: 16, t: 40, r: 16, b: 20),
          decoration: BoxDecoration(
            gradient: BlueHeaderLook.base,
            borderRadius: DS.circular(30),
            boxShadow: ApprovedShadows.coloured(ListingTone.indigo.g2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (fullName.isNotEmpty)
                Text(fullName, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(19, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(username, maxLines: 1, style: Ink3D.text(13, FontWeight.w400, DesignColors.onPrimary, letterSpacing: 0.3)),
              ),
              Gap.v(14),
              FittedBox(fit: BoxFit.scaleDown, child: UsernameQrCard(username: username, initial: initial, semanticsLabel: BuddyStrings.qrLabel, side: 214, badge: false)),
            ],
          ),
        ),
        ExcludeSemantics(
          child: Container(
            width: face,
            height: face,
            alignment: Alignment.center,
            decoration: BoxDecoration(gradient: ListingTone.indigo.gradient, shape: BoxShape.circle, border: Border.all(color: DesignColors.surface, width: DS.s(4))),
            child: initial.isEmpty
                ? Icon(Icons.person_rounded, size: DS.s(26), color: DesignColors.onPrimary)
                : Text(initial, maxLines: 1, textScaler: TextScaler.noScaling, style: Ink3D.text(24, FontWeight.w700, DesignColors.onPrimary, letterSpacing: 0)),
          ),
        ),
      ],
    );
  }
}
