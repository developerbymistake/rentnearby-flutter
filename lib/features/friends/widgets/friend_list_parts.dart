import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/design.dart';
import '../../../widgets/empty_section_line.dart';
import '../../social/shared/social_strings.dart';

enum ListLoad { idle, loading, ready, offline, failed }

/// One paged list of a friends screen: items, load state, the keyset cursor and a generation that drops stale answers.
class PeopleList<T> {
  PeopleList();

  final items = <T>[].obs;
  final state = ListLoad.idle.obs;
  final total = 0.obs;
  final loadingMore = false.obs;
  String? cursor;
  int gen = 0;

  bool get hasMore => cursor != null;

  void clear() {
    items.clear();
    cursor = null;
    total.value = 0;
    state.value = ListLoad.idle;
    gen++;
  }
}

/// Small caps label over a list (mock `.sec3`, e.g. "12 FRIENDS").
class PeopleLabel extends StatelessWidget {
  const PeopleLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: DS.gapInsets(l: 22, t: 18, r: 22, b: 8),
        child: Text(text.toUpperCase(), style: Ink3D.text(12, FontWeight.w700, Ink3D.grey, letterSpacing: 0.8)),
      );
}

/// Loading, offline, failed and empty states of a list. [emptyLine] without a title = the heading and one line.
abstract final class PeopleStates {
  static const Key blankKey = ValueKey('people_list_blank');
  static const Key emptyLineKey = ValueKey('people_list_empty_line');

  static Widget? of(ListLoad state, {required bool empty, required String? emptyTitle, String? emptyLine, String? heading, required VoidCallback onRetry, String? emptyArt}) {
    switch (state) {
      case ListLoad.idle:
      case ListLoad.loading:
        return Padding(
          padding: DS.gapInsets(l: 20, t: 16, r: 20),
          child: Column(children: [
            for (var i = 0; i < 3; i++) ...[if (i > 0) Gap.v(10), SkeletonBox(height: DS.s(74), borderRadius: DS.circular(20))],
          ]),
        );
      case ListLoad.offline:
        return Padding(padding: DS.gapInsets(t: 30), child: StateCard.error(title: SocialStrings.offline, actionLabel: SocialStrings.retry, onAction: onRetry));
      case ListLoad.failed:
        return Padding(padding: DS.gapInsets(t: 30), child: StateCard.error(title: SocialStrings.failed, actionLabel: SocialStrings.retry, onAction: onRetry));
      case ListLoad.ready:
        if (!empty) return null;
        if (emptyTitle == null) {
          if (emptyLine == null) return const SizedBox.shrink(key: blankKey);
          return Column(
            key: emptyLineKey,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (heading != null) PeopleLabel(heading) else Gap.v(16),
              EmptySectionLine(emptyLine, padding: DS.gapInsets(l: 22, r: 22, b: 8)),
            ],
          );
        }
        return Padding(padding: DS.gapInsets(t: 30), child: StateCard(title: emptyTitle, message: emptyLine, asset: emptyArt ?? ListingArt.panda));
    }
  }
}

class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({super.key, required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) => loading
      ? Padding(
          padding: DS.gapInsets(t: 16),
          child: Center(child: SizedBox.square(dimension: DS.s(24), child: CircularProgressIndicator(strokeWidth: DS.s(2.5), color: ListingTone.indigo.g2))),
        )
      : const SizedBox.shrink();
}
