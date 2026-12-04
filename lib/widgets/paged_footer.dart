import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../config/paging_strings.dart';
import '../design/design.dart';
import '../utils/paged_list_controller.dart';

/// Loads the next page when the scroll view under it is within 600 dp of its end: on scroll, when its extents change, and
/// after the rows change. The last one matters: content that grows but stays shorter than the screen changes no extent and
/// sends no notification. Only the scroll view directly below counts (depth 0).
class PagedScrollTrigger extends StatefulWidget {
  PagedScrollTrigger({super.key, required PagedListController<Object?> controller, required this.child})
      : onNearEnd = controller.loadMore,
        lists = [controller.items];

  /// For a screen that pages more than one list in one scroll view: [lists] are the lists whose rows it shows.
  const PagedScrollTrigger.custom({super.key, required this.onNearEnd, required this.child, this.lists = const []});

  final VoidCallback onNearEnd;
  final List<RxList<Object?>> lists;
  final Widget child;

  static const double distance = 600;

  @override
  State<PagedScrollTrigger> createState() => _PagedScrollTriggerState();
}

class _PagedScrollTriggerState extends State<PagedScrollTrigger> {
  final _subs = <StreamSubscription<Object?>>[];
  ScrollPosition? _position;
  bool _queued = false;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(PagedScrollTrigger old) {
    super.didUpdateWidget(old);
    if (_same(old.lists, widget.lists)) return;
    _cancel();
    _listen();
    _afterFrame();
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  static bool _same(List<Object> a, List<Object> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  void _listen() {
    for (final list in widget.lists) {
      _subs.add(list.listen((_) => _afterFrame()));
    }
  }

  void _cancel() {
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    _subs.clear();
  }

  // Once the new rows are laid out, the position says whether the end is still near.
  void _afterFrame() {
    if (_queued || !mounted) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      final p = _position;
      if (mounted && p != null && p.hasContentDimensions && p.hasPixels) _check(p.extentAfter);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  // After the frame's work: a notification may arrive during layout, where no state may change.
  void _check(double extentAfter) {
    if (extentAfter <= DS.s(PagedScrollTrigger.distance)) scheduleMicrotask(_fire);
  }

  void _fire() {
    if (mounted) widget.onNearEnd();
  }

  bool _onScroll(ScrollMetrics metrics, int depth, BuildContext? source) {
    if (depth != 0) return false;
    if (source != null) _position = Scrollable.maybeOf(source)?.position ?? _position;
    _check(metrics.extentAfter);
    return false;
  }

  @override
  Widget build(BuildContext context) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _onScroll(n.metrics, n.depth, n.context),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _onScroll(n.metrics, n.depth, n.context),
          child: widget.child,
        ),
      );
}

/// The last row of a paged list: the load-more placeholder while the next page loads, a retry link after a failed one,
/// else nothing. A box widget (wrap it in SliverToBoxAdapter in a sliver list).
class PagedFooter extends StatelessWidget {
  const PagedFooter({super.key, required this.controller, this.tone = KitTone.brand});

  final PagedListController<Object?> controller;
  final KitTone tone;

  static const Key loadingKey = ValueKey('paged_footer_loading');
  static const Key retryKey = ValueKey('paged_footer_retry');

  @override
  Widget build(BuildContext context) => Obx(() {
        if (controller.moreFailed.value) {
          return Padding(
            key: retryKey,
            padding: DS.gapInsets(t: 4),
            child: Center(child: TextLink(label: PagingStrings.loadMoreFailed, tone: tone, onTap: controller.retryMore)),
          );
        }
        if (controller.loadingMore.value) {
          return Padding(
            key: loadingKey,
            padding: DS.gapInsets(t: 4),
            child: Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4))),
          );
        }
        return const SizedBox.shrink();
      });
}
