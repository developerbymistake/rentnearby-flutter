import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../widgets/paged_footer.dart';
import '../../explore/models/explore_models.dart';
import '../../explore/search/search_widgets.dart';
import '../../outings/list/outing_format.dart';
import '../../outings/outing_strings.dart';
import '../../plan_limits/plus_gate.dart';
import '../people_strings.dart';
import '../widgets/locked_person_card.dart';
import '../widgets/person_portrait_card.dart';
import 'people_filters.dart';
import 'people_going_controller.dart';

/// S9 "People going to `City`": 2-column portrait grid (pad 13, gap 13), then the locked cards of a free viewer.
/// The header, the Plans | People switch and the filter icon belong to the results screen that hosts this tab.
class PeopleGoingTab extends StatefulWidget {
  const PeopleGoingTab({
    super.key,
    required this.cityKey,
    required this.cityName,
    this.range,
    this.filters = PeopleFilters.none,
    this.onFiltersReset,
    this.controller,
    this.emptyText = PeopleStrings.noneFound,
    this.emptyTextKey,
  });

  /// The one line of the empty answer (the host's wording) and its key.
  final String emptyText;
  final Key? emptyTextKey;

  final int cityKey;
  final String cityName;
  final DateTimeRange? range;
  final PeopleFilters filters;

  /// The server refused stale advanced filters (downgrade): the host drops its copy.
  final VoidCallback? onFiltersReset;

  /// Tests pass their own controller.
  final PeopleGoingController? controller;

  static const Key gridKey = ValueKey('people_going_grid');
  static const Key loadingKey = ValueKey('people_going_loading');
  static const Key errorKey = ValueKey('people_going_error');
  static const Key emptyKey = ValueKey('people_going_empty');
  static Key cardKey(String userId) => ValueKey('people_going_card_$userId');
  static Key lockedKey(int i) => ValueKey('people_going_locked_$i');

  static double get pad => DS.gh(16);
  static double get gap => DS.gh(12);

  /// Grid card width for the content width [w].
  static double cardWidthOf(double w) => (w - pad * 2 - gap) / 2;

  @override
  State<PeopleGoingTab> createState() => _PeopleGoingTabState();
}

class _PeopleGoingTabState extends State<PeopleGoingTab> {
  late final String _tag = 'people-going-${identityHashCode(this)}';
  late final bool _owned = widget.controller == null;
  late final PeopleGoingController c = widget.controller ?? Get.put(PeopleGoingController(), tag: _tag);

  @override
  void initState() {
    super.initState();
    c.onPlusRequired = (d) async {
      if (!mounted) return;
      await PlusGate.show(context, PlusFeatures.peopleSearch, data: {'canUpgrade': d.canUpgrade, if (d.planStateWire.isNotEmpty) 'planState': d.planStateWire});
    };
    c.onFiltersReset = () => widget.onFiltersReset?.call();
    c.show(cityKey: widget.cityKey, range: widget.range, filters: widget.filters);
  }

  @override
  void didUpdateWidget(PeopleGoingTab old) {
    super.didUpdateWidget(old);
    if (old.cityKey != widget.cityKey || old.range != widget.range || old.filters != widget.filters) {
      c.show(cityKey: widget.cityKey, range: widget.range, filters: widget.filters);
    }
  }

  @override
  void dispose() {
    c.onPlusRequired = null;
    c.onFiltersReset = null;
    if (_owned) Get.delete<PeopleGoingController>(tag: _tag);
    super.dispose();
  }

  void _openGate() => PlusGate.show(context, PlusFeatures.peopleSearch);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = math.min(box.maxWidth, AppFrame.tabletMaxWidth);
      final cardW = PeopleGoingTab.cardWidthOf(w);
      return Center(
        child: SizedBox(
          width: w,
          child: Obx(() {
            final st = c.state.value;
            final people = c.items.toList();
            final locked = c.lockedCount.value;
            final hasData = people.isNotEmpty || locked > 0;
            final bottom = MediaQuery.paddingOf(context).bottom + DS.gv(20);
            final slivers = <Widget>[
              if (hasData) ...[
                _grid(people, locked, cardW),
                SliverPadding(padding: EdgeInsets.only(bottom: bottom), sliver: SliverToBoxAdapter(child: PagedFooter(controller: c.list))),
              ] else if (st == PeopleLoad.idle || st == PeopleLoad.loading)
                SliverToBoxAdapter(child: _skeleton(cardW))
              else
                SearchMidSliver(child: _state(st)),
            ];
            return PagedScrollTrigger(
              controller: c.list,
              child: RefreshIndicator(
                onRefresh: c.retry,
                child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: slivers),
              ),
            );
          }),
        ),
      );
    });
  }

  Widget _grid(List<PersonGoing> people, int locked, double cardW) {
    final extent = PersonPortraitCard.heightOf(context, cardW, size: PortraitSize.grid, withWhen: true);
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(PeopleGoingTab.pad, DS.gv(6), PeopleGoingTab.pad, 0),
      sliver: SliverGrid.builder(
        key: PeopleGoingTab.gridKey,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: PeopleGoingTab.gap,
          mainAxisSpacing: PeopleGoingTab.gap,
          mainAxisExtent: extent,
        ),
        itemCount: people.length + locked,
        itemBuilder: (_, i) {
          if (i < people.length) {
            final p = people[i];
            return PersonPortraitCard(
              key: PeopleGoingTab.cardKey(p.userId),
              person: p,
              width: cardW,
              size: PortraitSize.grid,
              whenLine: OutingFormat.when(p.when),
            );
          }
          final k = i - people.length;
          return Tap3D(
            tapKey: PeopleGoingTab.lockedKey(k),
            onTap: _openGate,
            label: PeopleStrings.lockedCardLabel,
            exclude: true,
            child: LockedPersonCard(seed: 'going_$k', radius: 22, lockSize: 52),
          );
        },
      ),
    );
  }

  Widget _skeleton(double cardW) {
    final extent = PersonPortraitCard.heightOf(context, cardW, size: PortraitSize.grid, withWhen: true);
    return Padding(
      key: PeopleGoingTab.loadingKey,
      padding: EdgeInsets.fromLTRB(PeopleGoingTab.pad, DS.gv(6), PeopleGoingTab.pad, 0),
      child: Column(children: [
        for (var r = 0; r < 2; r++) ...[
          if (r > 0) SizedBox(height: PeopleGoingTab.gap),
          Row(children: [
            SkeletonBox(width: cardW, height: extent, borderRadius: DS.circular(17)),
            SizedBox(width: PeopleGoingTab.gap),
            SkeletonBox(width: cardW, height: extent, borderRadius: DS.circular(17)),
          ]),
        ],
      ]),
    );
  }

  Widget _state(PeopleLoad st) => st == PeopleLoad.ready
      ? KeyedSubtree(key: PeopleGoingTab.emptyKey, child: SearchEmptyCard(widget.emptyText, key: widget.emptyTextKey))
      : SearchErrorCard(
          key: PeopleGoingTab.errorKey,
          title: st == PeopleLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
          actionLabel: OutingStrings.retry,
          onAction: c.retry,
        );
}
