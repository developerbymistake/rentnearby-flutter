import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../config/paging_strings.dart';
import '../design/design.dart';
import '../utils/paged_list_controller.dart';
import 'paged_footer.dart';

class PagedInScrollTail extends StatefulWidget {
  const PagedInScrollTail({super.key, required this.controller});

  final PagedListController<Object?> controller;

  @override
  State<PagedInScrollTail> createState() => _PagedInScrollTailState();
}

class _PagedInScrollTailState extends State<PagedInScrollTail> {
  ScrollPosition? _position;
  bool _queued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = Scrollable.maybeOf(context)?.position;
    if (!identical(next, _position)) {
      _position?.removeListener(_check);
      _position = next?..addListener(_check);
    }
    _afterFrame();
  }

  @override
  void didUpdateWidget(PagedInScrollTail old) {
    super.didUpdateWidget(old);
    _afterFrame();
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    super.dispose();
  }

  void _afterFrame() {
    if (_queued || !mounted) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      _check();
    });
  }

  // Never changes state inside layout: the load starts in a microtask.
  void _check() {
    final p = _position;
    if (!mounted || p == null || !p.hasContentDimensions || !p.hasPixels) return;
    if (p.extentAfter <= DS.s(PagedScrollTrigger.distance)) scheduleMicrotask(_load);
  }

  void _load() {
    if (!mounted) return;
    final c = widget.controller;
    if (c.state.value == PagedState.idle) {
      unawaited(c.load());
    } else {
      unawaited(c.loadMore());
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final c = widget.controller;
        final state = c.state.value;
        c.items.length;
        c.loadingMore.value;
        _afterFrame();
        if (state == PagedState.failed || state == PagedState.offline) {
          return Padding(
            padding: DS.gapInsets(t: 4),
            child: Center(child: TextLink(label: PagingStrings.loadMoreFailed, onTap: c.load)),
          );
        }
        if (state == PagedState.loading) {
          return Padding(
            padding: DS.gapInsets(t: 4),
            child: Center(child: TemplatePlaceholder(height: DS.s(8), width: DS.s(60), radius: DS.radius(4))),
          );
        }
        return PagedFooter(controller: c);
      });
}
