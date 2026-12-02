import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../design/extra/ext_buddy.dart';
import '../../friends/find/scan_to_add.dart';
import '../buddy_strings.dart';

class UsernameQrSheet extends StatelessWidget {
  const UsernameQrSheet({super.key, required this.username, required this.name});

  final String username;
  final String name;

  static const double _closeFont = 17;
  static const Key scanKey = ValueKey('username_qr_scan');
  static const Key findKey = ValueKey('username_qr_find');

  static Future<void> show(BuildContext context, {required String username, required String name}) =>
      SheetFrame.show<void>(context, builder: (_) => UsernameQrSheet(username: username, name: name));

  // The sheet closes first; the scan or the username sheet then opens from the page below.
  static void _then(BuildContext context, Future<void> Function(BuildContext c) run) {
    final host = Navigator.of(context).context;
    Navigator.of(context).pop();
    run(host);
  }

  @override
  Widget build(BuildContext context) {
    final fullName = name.trim();
    return SheetFrame(
      title: BuddyStrings.qrTitle,
      subtitle: BuddyStrings.qrSubtitle,
      tone: BuddyInk.tone,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: DS.gh(18),
            children: [
              TextLink(key: scanKey, label: BuddyStrings.scanQr, onTap: () => _then(context, (c) => const ScanToAdd().start(c))),
              TextLink(key: findKey, label: BuddyStrings.findByUsername, onTap: () => _then(context, (c) => const ScanToAdd().findByUsername(c))),
            ],
          ),
          Gap.v(8),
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
          Gap.v(10),
          UsernameQrCard(username: username, initial: BuddyStrings.initialOf(name), semanticsLabel: BuddyStrings.qrLabel),
          Gap.v(10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(username, maxLines: 1, style: Ink3D.text(19, FontWeight.w700, DesignColors.tealDeep, letterSpacing: 0.3)),
          ),
          if (fullName.isNotEmpty)
            Padding(
              padding: DS.insets(t: 2),
              child: Text(
                fullName,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Ink3D.text(13, FontWeight.w400, Ink3D.copy, letterSpacing: 0),
              ),
            ),
        ],
      ),
    );
  }
}
