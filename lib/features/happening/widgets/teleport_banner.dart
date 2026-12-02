import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../outings/feed/feed_card.dart';
import '../happening_strings.dart';

// Colours of the Happening tab (whats_happening_mock.html `.tele`, `.evt`, `.emptyc`, `.gp`) on existing palette tokens.
abstract final class HappeningLook {
  static LinearGradient get teleport =>
      LinearGradient(colors: [ListingPalette.teal.g1, ListingPalette.teal.g2], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static Color get teleportShadow => ListingPalette.teal.shadow.withValues(alpha: Alpha.v30);
  static const Color scrimTop = Color(0x000A0E28);
  static const Color scrimBottom = Color(0xC70A0E28);
  static const Color tileShadow = Color(0x333C4696);
  static const Color dateChip = Color(0x6B141932);
  static LinearGradient get pale =>
      LinearGradient(colors: [ListingPalette.forest.page, ListingPalette.forest.tint], begin: Alignment.topLeft, end: Alignment.bottomRight);
  static Color get green => ListingPalette.forest.g2;
  static Color get greenHalo => ListingPalette.forest.g2.withValues(alpha: Alpha.v14);
  static Color get pinFill => ListingPalette.forest.tint;
}

/// The green "Teleport Anywhere" card (mock `tele()`): the only way to look at another district.
class TeleportBanner extends StatelessWidget {
  const TeleportBanner({super.key, required this.onTap});

  final VoidCallback onTap;

  static const Key tapKey = ValueKey('teleport_banner');

  @override
  Widget build(BuildContext context) {
    return Tap3D(
      tapKey: tapKey,
      onTap: onTap,
      label: '${HappeningStrings.teleportTitle}. ${HappeningStrings.teleportLine}',
      exclude: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: HappeningLook.teleport,
          borderRadius: DS.circular(20),
          boxShadow: DS.shadows([BoxShadow(color: HappeningLook.teleportShadow, offset: const Offset(0, 8), blurRadius: 16)]),
        ),
        child: Stack(
          children: [
            Positioned(
              right: DS.s(-6),
              top: DS.s(2),
              child: Transform.rotate(
                angle: 0.14,
                child: const Opacity(opacity: 0.95, child: Art3D(asset: ListingArt.airplane, size: 86, shadowOffset: Offset(3, 5), shadowBlur: 4)),
              ),
            ),
            Padding(
              padding: DS.insets(l: 16, t: 14, r: 16, b: 14),
              child: Row(
                children: [
                  Container(
                    width: DS.s(44),
                    height: DS.s(44),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: Alpha.v22), borderRadius: DS.circular(14)),
                    child: const Art3D(asset: ListingArt.airplane, size: 30, shadowOffset: Offset(2, 3), shadowBlur: 2),
                  ),
                  SizedBox(width: DS.gh(12)),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: DS.s(62)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(HappeningStrings.teleportTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: FeedCardFrame.titleStyle.copyWith(color: Colors.white)),
                          SizedBox(height: DS.gv(1)),
                          Text(HappeningStrings.teleportLine, maxLines: 2, overflow: TextOverflow.ellipsis, style: FeedCardFrame.lineStyle.copyWith(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
