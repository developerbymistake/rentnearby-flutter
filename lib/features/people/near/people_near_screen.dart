import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../config/app_frame.dart';
import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../explore/models/explore_models.dart';
import '../../friends/widgets/friend_list_parts.dart';
import '../../outings/outing_strings.dart';
import '../../plan_limits/plus_gate.dart';
import '../going/people_going_controller.dart';
import '../going/people_going_tab.dart';
import '../people_strings.dart';
import '../widgets/person_portrait_card.dart';
import 'near_people_controller.dart';

/// G1 "People Near You": plain big header, 2-column portrait grid (pad 13, gap 13), keyset paging. No filter icon (Z19).
class PeopleNearScreen extends StatefulWidget {
  const PeopleNearScreen({super.key, this.cityKey, this.controller});

  /// The teleport city of the Happening tab; null = the viewer's own district.
  final int? cityKey;

  /// Tests pass their own controller.
  final NearPeopleController? controller;

  static const Key gridKey = ValueKey('people_near_grid');
  static const Key loadingKey = ValueKey('people_near_loading');
  static const Key errorKey = ValueKey('people_near_error');
  static const Key emptyKey = ValueKey('people_near_empty');
  static Key cardKey(String userId) => ValueKey('people_near_card_$userId');

  @override
  State<PeopleNearScreen> createState() => _PeopleNearScreenState();
}

class _PeopleNearScreenState extends State<PeopleNearScreen> {
  late final String _tag = 'people-near-${identityHashCode(this)}';
  late final bool _owned = widget.controller == null;
  late final NearPeopleController c = widget.controller ?? Get.put(NearPeopleController(cityKey: widget.cityKey), tag: _tag);

  @override
  void initState() {
    super.initState();
    c.onPlusRequired = (d) async {
      if (!mounted) return;
      await PlusGate.show(context, PlusFeatures.nearMe,
          data: {'canUpgrade': d.canUpgrade, if (d.planStateWire.isNotEmpty) 'planState': d.planStateWire}, line: PeopleStrings.nearLockedLine);
      if (mounted) _leave();
    };
    c.open();
  }

  /// Leaves G1 itself: a page the sheet opened on top (Plans & Billing) stays where it is.
  void _leave() {
    final route = ModalRoute.of(context);
    if (route == null || !route.isActive) return;
    final nav = Navigator.of(context);
    if (route.isCurrent) {
      nav.maybePop();
    } else {
      nav.removeRoute(route);
    }
  }

  @override
  void dispose() {
    c.onPlusRequired = null;
    if (_owned) Get.delete<NearPeopleController>(tag: _tag);
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(600)) c.loadMore();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: DesignColors.scaffold,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: FlowLook.pageGradient()),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppFrame.tabletMaxWidth),
                child: const PlainHeader(title: PeopleStrings.nearTitle),
              ),
            ),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: _body())),
          ],
        ),
      ),
    );
  }

  Widget _body() => LayoutBuilder(builder: (context, box) {
        final w = math.min(box.maxWidth, AppFrame.tabletMaxWidth);
        final cardW = PeopleGoingTab.cardWidthOf(w);
        return Center(
          child: SizedBox(
            width: w,
            child: Obx(() {
              final st = c.state.value;
              final people = c.items.toList();
              final more = c.loadingMore.value;
              final bottom = MediaQuery.paddingOf(context).bottom + DS.gv(20);
              return NotificationListener<ScrollNotification>(
                onNotification: _onScroll,
                child: RefreshIndicator(
                  onRefresh: c.retry,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      if (people.isNotEmpty) ...[
                        _grid(people, cardW, more ? DS.gv(8) : bottom),
                        if (more) SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(bottom: bottom), child: const LoadMoreFooter(loading: true))),
                      ] else
                        SliverToBoxAdapter(child: _state(st, cardW)),
                    ],
                  ),
                ),
              );
            }),
          ),
        );
      });

  Widget _grid(List<PersonCard> people, double cardW, double bottom) => SliverPadding(
        padding: EdgeInsets.fromLTRB(PeopleGoingTab.pad, DS.gv(12), PeopleGoingTab.pad, bottom),
        sliver: SliverGrid.builder(
          key: PeopleNearScreen.gridKey,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: PeopleGoingTab.gap,
            mainAxisSpacing: PeopleGoingTab.gap,
            mainAxisExtent: PersonPortraitCard.heightOf(context, cardW, size: PortraitSize.grid),
          ),
          itemCount: people.length,
          itemBuilder: (_, i) => PersonPortraitCard(key: PeopleNearScreen.cardKey(people[i].userId), person: people[i], width: cardW, size: PortraitSize.grid),
        ),
      );

  Widget _state(PeopleLoad st, double cardW) {
    switch (st) {
      case PeopleLoad.failed || PeopleLoad.offline:
        return Padding(
          key: PeopleNearScreen.errorKey,
          padding: DS.gapInsets(t: 40),
          child: StateCard.error(
            title: st == PeopleLoad.offline ? OutingStrings.offlineAction : OutingStrings.failed,
            actionLabel: OutingStrings.retry,
            onAction: c.retry,
          ),
        );
      case PeopleLoad.ready:
        return Padding(key: PeopleNearScreen.emptyKey, padding: DS.gapInsets(t: 16), child: const EmptySectionLine(PeopleStrings.noneNear));
      case PeopleLoad.idle || PeopleLoad.loading:
        final extent = PersonPortraitCard.heightOf(context, cardW, size: PortraitSize.grid);
        return Padding(
          key: PeopleNearScreen.loadingKey,
          padding: EdgeInsets.fromLTRB(PeopleGoingTab.pad, DS.gv(12), PeopleGoingTab.pad, 0),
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
  }
}
