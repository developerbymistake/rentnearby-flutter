import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../design/design.dart';
import '../../../buddy/buddies/models/buddy_models.dart';
import '../../../buddy/shared/buddy_look.dart';
import '../../../buddy/shared/widgets/buddy_page.dart';
import '../../../buddy/shared/widgets/buddy_snack.dart';
import '../../../buddy/shared/widgets/note_banner.dart';
import '../../b/widgets/sliding_tabs.dart';
import '../../shared/social_models.dart';
import '../../shared/social_nav.dart';
import '../../shared/widgets/person_actions.dart';
import '../people/people_widgets.dart';
import '../social_strings_a.dart';
import '../widgets/social_chips_a.dart';
import 'connections_strings.dart';
import 'connections_widgets.dart';
import 'follow_requests_controller.dart';

class FollowRequestsScreen extends StatefulWidget {
  const FollowRequestsScreen({super.key, this.tab = SocialNav.tabReceived});

  final String tab;

  static const List<String> tabLabels = [ConnectionsStrings.received, ConnectionsStrings.sent];

  static Key cancelKey(String userId) => ValueKey('cancel_request_$userId');

  @override
  State<FollowRequestsScreen> createState() => _FollowRequestsScreenState();
}

class _FollowRequestsScreenState extends State<FollowRequestsScreen> {
  late final String _tag = 'follow-requests-${identityHashCode(this)}';
  late final FollowRequestsController c = Get.put(FollowRequestsController(tab: widget.tab), tag: _tag);

  @override
  void dispose() {
    Get.delete<FollowRequestsController>(tag: _tag);
    super.dispose();
  }

  void _snack(String? error, {String? done}) {
    if (!mounted) return;
    if (error != null) {
      BuddySnack.show(context, error, danger: true);
    } else if (done != null) {
      BuddySnack.show(context, done);
    }
  }

  Future<void> _answer(PersonRow r, bool accept) async => _snack(await c.answer(r.person.userId, accept: accept));

  Future<void> _cancel(PersonRow r) async => _snack(await c.cancel(r.person.userId), done: ConnectionsStrings.requestCancelled);

  Future<void> _menu(PersonRow r) =>
      PersonActions.showMenu(context, person: r.person, contextName: BuddyContext.profile, onBlocked: () => c.onBlocked(r.person.userId));

  Widget _received() => Obx(() {
        final list = c.received;
        final items = list.items.toList();
        final state = PeopleStates.of(list.state.value,
            empty: items.isEmpty, emptyTitle: SocialStringsA.noRequests, emptyLine: SocialStringsA.requestsNote, onRetry: c.loadReceived);
        if (state != null) return state;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Gap.v(16),
          PeopleCard(children: [
            for (final r in items)
              SocialPersonTile(
                key: ValueKey('request_${r.person.userId}'),
                person: r.person,
                subtitle: SocialStringsA.wantsToFollow,
                mutualText: SocialPersonTile.mutualOf(r),
                onTap: () => SocialNav.openTraveller(r.person.userId),
                onMenu: () => _menu(r),
                actions: Row(
                  children: [
                    Expanded(
                      child: GradientPillButton(
                        key: ValueKey('accept_${r.person.userId}'),
                        tone: BuddyLook.teal,
                        label: SocialStringsA.accept,
                        height: SocialButtonsA.midHeight,
                        fontSize: SocialButtonsA.midFont,
                        onTap: () => _answer(r, true),
                      ),
                    ),
                    Gap.h(12),
                    Expanded(
                      child: WhitePillButton(
                        key: ValueKey('decline_${r.person.userId}'),
                        tone: ListingTone.indigo,
                        label: SocialStringsA.decline,
                        neutral: true,
                        height: SocialButtonsA.midHeight,
                        fontSize: SocialButtonsA.midFont,
                        onTap: () => _answer(r, false),
                      ),
                    ),
                  ],
                ),
              ),
          ]),
          LoadMoreFooter(loading: list.loadingMore.value),
          const NoteBanner(art: BuddyArt.locked, text: SocialStringsA.requestsNote),
        ]);
      });

  Widget _note() => Padding(
        padding: DS.gapInsets(l: 22, t: 14, r: 22),
        child: Text(ConnectionsStrings.cancelNote, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
      );

  Widget _sent() => Obx(() {
        final list = c.sent;
        final items = list.items.toList();
        final state = PeopleStates.of(list.state.value,
            empty: items.isEmpty, emptyTitle: ConnectionsStrings.noSent, emptyLine: ConnectionsStrings.noSentLine, onRetry: c.loadSent);
        if (state != null) return state;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Gap.v(16),
          PeopleCard(children: [
            for (final r in items)
              ConnectionRow(
                key: ValueKey('sent_${r.person.userId}'),
                person: r.person,
                line: SocialPersonTile.mutualOf(r) ?? ConnectionsStrings.requestedLine,
                onTap: () => SocialNav.openTraveller(r.person.userId),
                onMenu: () => _menu(r),
                trailing: RowPill(key: FollowRequestsScreen.cancelKey(r.person.userId), label: ConnectionsStrings.cancel, onTap: () => _cancel(r)),
              ),
          ]),
          LoadMoreFooter(loading: list.loadingMore.value),
          _note(),
        ]);
      });

  @override
  Widget build(BuildContext context) {
    return Obx(() => BuddyPage(
          title: ConnectionsStrings.followRequests,
          subtitle: c.onReceived ? SocialStringsA.waiting(c.received.total.value) : ConnectionsStrings.sentCount(c.sent.total.value),
          scroll: false,
          top: SlidingTabs(labels: FollowRequestsScreen.tabLabels, selected: c.selected.value, onTap: c.select, tone: ListingTone.indigo, margin: DS.gapInsets(l: 18, t: 14, r: 18)),
          body: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth == 0 && n.metrics.pixels >= n.metrics.maxScrollExtent - DS.s(300)) c.loadCurrent(more: true);
              return false;
            },
            child: RefreshIndicator(
              onRefresh: c.refreshAll,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(bottom: DS.s(24)),
                child: c.onReceived ? _received() : _sent(),
              ),
            ),
          ),
        ));
  }
}
