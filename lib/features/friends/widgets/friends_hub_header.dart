import 'package:bakhli/design/extra/ext_chat.dart';
import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../find/scan_to_add.dart';
import '../friends_strings.dart';

/// Plain header of the Friends page: back, title and subtitle, then Search (find by username) and Scan QR.
class FriendsHubHeader extends StatelessWidget {
  const FriendsHubHeader({super.key, required this.onBack, this.scanner = const ScanToAdd()});

  final VoidCallback onBack;
  final ScanToAdd scanner;

  static const Key searchKey = ValueKey('friends_header_search');
  static const Key qrKey = ValueKey('friends_header_qr');

  static Widget _line(String text, TextStyle style) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, softWrap: false, style: style),
      );

  Widget _qrButton(BuildContext context) => ChatRoundButton3D(
        key: qrKey,
        icon: Icons.qr_code_2_rounded,
        tooltip: FriendsStrings.scanQr,
        tone: ListingTone.indigo,
        size: HeaderButton3D.size,
        scaled: false,
        onTap: () => scanner.start(context),
      );

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 340;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(DS.s(18), DS.s(10), DS.s(18), 0),
        child: Row(
          children: [
            ChatRoundButton3D(icon: Icons.chevron_left_rounded, onTap: onBack, tooltip: 'Back', tone: ListingTone.indigo, size: HeaderButton3D.size, scaled: false),
            Gap.h(12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: _line(FriendsStrings.friends, Ink3D.text(narrow ? 24 : 28, FontWeight.w700, Ink3D.title, height: 1.2))),
                  _line(FriendsStrings.travelConnections, Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.35)),
                ],
              ),
            ),
            Gap.h(8),
            RoundIconButton3D(
              key: searchKey,
              asset: ListingArt.search,
              size: HeaderButton3D.size,
              scaled: false,
              semanticsLabel: FriendsStrings.findByUsername,
              onTap: () => scanner.findByUsername(context),
            ),
            Gap.h(10),
            _qrButton(context),
          ],
        ),
      ),
    );
  }
}
