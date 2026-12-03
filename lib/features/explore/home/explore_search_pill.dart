import 'package:flutter/material.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../nearby/widgets/place_search_bar.dart';
import '../explore_nav.dart';
import 'explore_strings.dart';

/// S1: the fixed search strip under the Explore header (mock `.sb2`), shown in every state; a tap opens the search page.
class ExploreSearchPill extends StatelessWidget {
  const ExploreSearchPill({super.key, this.onTap});

  /// Null = `ExploreNav.openSearch()`.
  final VoidCallback? onTap;

  static const Key pillKey = ValueKey('explore_search_pill');

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
        child: PlaceSearchBarView(
          key: pillKey,
          compact: true,
          hint: ExploreStrings.searchHint,
          art: TravelIcon.search,
          margin: EdgeInsets.fromLTRB(DS.s(18), 0, DS.s(18), DS.gv(20)),
          onTap: onTap ?? () => ExploreNav.openSearch(),
        ),
      ),
    );
  }
}
