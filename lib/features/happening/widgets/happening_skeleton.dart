import 'package:flutter/material.dart';

import '../../../design/design.dart';

/// S1 first load (mock section 7): banner, title bar, two rail cards, title bar, two event tiles.
class HappeningSkeleton extends StatelessWidget {
  const HappeningSkeleton({super.key});

  static const Key skeletonKey = ValueKey('happening_skeleton');

  @override
  Widget build(BuildContext context) {
    return Column(
      key: skeletonKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: DS.insets(l: 18, r: 18).copyWith(top: DS.gv(18)),
          child: SkeletonBox(height: DS.s(68), borderRadius: DS.circular(20)),
        ),
        Padding(
          padding: DS.gapInsets(l: 18, t: 26, r: 18, b: 12),
          child: SkeletonBox(width: DS.s(180), height: DS.s(22), borderRadius: DS.circular(12)),
        ),
        SizedBox(
          height: DS.s(217),
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: DS.insets(l: 18, r: 18),
            children: [
              SkeletonBox(width: DS.s(152), height: DS.s(217), borderRadius: DS.circular(22)),
              SizedBox(width: DS.gh(13)),
              SkeletonBox(width: DS.s(152), height: DS.s(217), borderRadius: DS.circular(22)),
            ],
          ),
        ),
        Padding(
          padding: DS.gapInsets(l: 18, t: 30, r: 18, b: 12),
          child: SkeletonBox(width: DS.s(170), height: DS.s(22), borderRadius: DS.circular(12)),
        ),
        Padding(
          padding: DS.insets(l: 12, r: 12),
          child: Row(
            children: [
              Expanded(child: SkeletonBox(height: DS.s(238), borderRadius: DS.circular(17))),
              SizedBox(width: DS.gh(12)),
              Expanded(child: SkeletonBox(height: DS.s(238), borderRadius: DS.circular(17))),
            ],
          ),
        ),
      ],
    );
  }
}
