import 'package:flutter/material.dart';

import '../../../design/design.dart';

// Raw colours of the Explore kit (explore_tab_mock.html `.ac:before`, `.dt .ap:before`).
abstract final class ExploreLook {
  static const Color activeDot = Color(0xFF52E27E);

  // Home cards (home_premium_mock.html B): glass panel, kind tags and the ticket's tear line.
  static const Color glass = Color(0xE0FFFFFF);
  static const Color planTag = DesignColors.brandRoyal;
  static const Color eventTag = Color(0xFFFF8A3D);
  static const Color tearLine = Color(0xFFE1E5F2);
}

/// The round chevron of a section title (mock `.rh2 .ar`); used as `TitleRow3D(trailing:)`, never a text link.
class RailChevron extends StatelessWidget {
  const RailChevron({super.key, required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  static String label(String title) => 'More $title';

  @override
  Widget build(BuildContext context) {
    return Tap3D(
      onTap: onTap,
      label: label(title),
      exclude: true,
      child: SizedBox(
        width: DS.s(44),
        height: DS.s(44),
        child: Align(
          alignment: Alignment.centerRight,
          child: Container(
            width: DS.s(30.5),
            height: DS.s(30.5),
            decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: ApprovedShadows.white),
            child: Icon(Icons.chevron_right_rounded, size: DS.s(20), color: ListingTone.indigo.text),
          ),
        ),
      ),
    );
  }
}
