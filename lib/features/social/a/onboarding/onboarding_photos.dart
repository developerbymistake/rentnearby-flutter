import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../config/user_photos_strings.dart';
import '../../../../controllers/user_photos_controller.dart';
import '../../../../design/design.dart';
import '../../../../design/extra/ext_auth.dart';
import '../../../../utils/app_toast.dart';
import '../../../../utils/photo_upload/slot_photo_pick.dart';
import '../photos/photos_strings.dart';
import 'onboarding_steps.dart';

enum PhotoSlotState { active, disabled, filled }

enum PhotoBadge { none, close }

/// One photo box: empty (camera art, label, "+"), faded (not yet reachable) or filled (picture, Main tag, red X).
class PhotoSlot extends StatelessWidget {
  const PhotoSlot({
    super.key,
    required this.side,
    required this.label,
    required this.state,
    this.sub,
    this.image,
    this.main = false,
    this.badge = PhotoBadge.none,
    this.fresh = false,
    this.progress,
    this.bad = false,
    this.problem,
    this.onTap,
    this.onBadge,
    this.semantics,
    this.badgeSemantics,
  });

  final double side;
  final String label;
  final String? sub;
  final PhotoSlotState state;
  final Widget? image;
  final bool main;
  final PhotoBadge badge;
  final bool fresh;
  final double? progress;
  final bool bad;
  /// Why this picture cannot be sent, written over it.
  final String? problem;
  final VoidCallback? onTap;
  final VoidCallback? onBadge;
  final String? semantics;
  final String? badgeSemantics;

  static const Key progressKey = ValueKey('photo_slot_progress');
  static const Key closeKey = ValueKey('photo_slot_close');
  static const Key refusedKey = ValueKey('photo_slot_refused');

  @override
  Widget build(BuildContext context) {
    final filled = state == PhotoSlotState.filled;
    final off = state == PhotoSlotState.disabled;
    final working = progress != null;
    final radius = DS.circular(main ? 26 : 20);
    final b = DS.s(main ? 32 : 26);
    final inset = DS.s(main ? 10 : 6);
    final hit = DS.s(6);
    final labelStyle = Ink3D.text(
      main ? 14 : 12,
      FontWeight.w700,
      Ink3D.title,
      letterSpacing: 0,
    );
    final box = SizedBox(
      width: side,
      height: side,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              color: ObLook.photoDisc,
              borderRadius: radius,
              border: Border.all(
                color: bad ? AuthInk.ringBad : Colors.white,
                width: DS.s(bad ? 3 : 4),
              ),
              boxShadow: bad
                  ? AuthInk.focusShadow(AuthInk.ringBad)
                  : DS.shadows(const [
                      BoxShadow(
                        color: ObLook.photoShadow,
                        offset: Offset(1.1, 4),
                        blurRadius: 14,
                      ),
                    ]),
            ),
            child: ClipRRect(
              borderRadius: DS.circular(main ? 22 : 16),
              child: filled
                  ? SizedBox.expand(child: image ?? const SizedBox.shrink())
                  : Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            ListingArt.camera,
                            width: side * (main ? 0.3 : 0.34),
                            height: side * (main ? 0.3 : 0.34),
                          ),
                          SizedBox(height: DS.s(main ? 8 : 4)),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: labelStyle,
                          ),
                          if (sub != null)
                            Text(
                              sub!,
                              textAlign: TextAlign.center,
                              style: OnbLook.captionStyle,
                            ),
                        ],
                      ),
                    ),
            ),
          ),
          if (working)
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.all(DS.s(4)),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: DesignColors.overlayWhite,
                    borderRadius: radius,
                  ),
                  child: Center(
                    child: SizedBox.square(
                      dimension: DS.s(main ? 38 : 26),
                      child: CircularProgressIndicator(
                        key: progressKey,
                        strokeWidth: DS.s(3.2),
                        value: progress! > 0 ? progress : null,
                        color: OnbLook.navy,
                        backgroundColor: DesignColors.scrimMid,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (problem != null && filled && !working)
            // Stays under the remove button: in a small box with large text the line shrinks instead.
            Positioned(
              left: DS.s(main ? 4 : 3),
              right: DS.s(main ? 4 : 3),
              top: inset + b + DS.s(2),
              bottom: DS.s(main ? 4 : 3),
              child: IgnorePointer(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    key: refusedKey,
                    width: side - DS.s(main ? 8 : 6),
                    padding: DS.sym(h: 4, v: 4),
                    decoration: BoxDecoration(color: ObLook.bad, borderRadius: DS.circular(main ? 18 : 13)),
                    child: ExcludeSemantics(
                      child: Text(
                        problem!,
                        textAlign: TextAlign.center,
                        style: Ink3D.text(11, FontWeight.w700, Colors.white, letterSpacing: 0),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (filled && main && !working)
            Positioned(
              left: inset,
              top: inset,
              child: Container(
                padding: DS.sym(h: 10, v: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: DS.circular(12),
                  boxShadow: DS.shadows(Ink3D.whiteBtn),
                ),
                child: Text(
                  PhotosStrings.mainTag,
                  style: Ink3D.text(
                    11.5,
                    FontWeight.w700,
                    OnbLook.navy,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          if (fresh && !working && problem == null)
            Positioned(
              left: inset,
              bottom: inset,
              child: Container(
                padding: DS.sym(h: 8, v: 2),
                decoration: BoxDecoration(
                  color: ListingTone.forest.g2,
                  borderRadius: DS.circular(10),
                ),
                child: Text(
                  PhotosStrings.newTag,
                  style: Ink3D.text(
                    11,
                    FontWeight.w700,
                    Colors.white,
                    letterSpacing: 0,
                  ),
                ),
              ),
            ),
          if (!off && !working && (!filled || badge == PhotoBadge.close))
            Positioned(
              right: inset - hit,
              top: filled ? inset - hit : null,
              bottom: filled ? null : inset - hit,
              child: Tap3D(
                tapKey: filled ? closeKey : null,
                onTap: filled ? onBadge : null,
                label: filled ? badgeSemantics : null,
                exclude: true,
                child: Padding(
                  padding: EdgeInsets.all(hit),
                  child: Container(
                    width: b,
                    height: b,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: filled ? null : OnbLook.fill,
                      color: filled ? Colors.white : null,
                      boxShadow: filled ? DS.shadows(Ink3D.whiteBtn) : null,
                      border: filled
                          ? null
                          : Border.all(color: Colors.white, width: DS.s(2.5)),
                    ),
                    child: Icon(
                      filled ? Icons.close_rounded : Icons.add_rounded,
                      size: DS.s(main ? 18 : 15),
                      color: filled ? ObLook.bad : Colors.white,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    final slot = off
        ? Opacity(
            opacity: Alpha.v40,
            child: ExcludeSemantics(child: box),
          )
        : box;
    if (off || onTap == null) return slot;
    return Tap3D(onTap: onTap, label: semantics, exclude: false, child: slot);
  }
}

enum PhotosMode { onboarding, manager }

class PhotosBody extends StatelessWidget {
  const PhotosBody({
    super.key,
    required this.controller,
    this.mode = PhotosMode.onboarding,
    this.onTapFilled,
  });

  final UserPhotosController controller;
  final PhotosMode mode;

  final void Function(BuildContext context, int index)? onTapFilled;

  static const Key statusKey = ValueKey('photos_status');
  static const Key captionKey = ValueKey('photos_caption');

  static Future<void> addFlow(
    BuildContext context,
    UserPhotosController c,
  ) async {
    final paths = await c.pickOnce(() => SlotPhotoPick.add(context, c.free));
    if (paths == null || paths.isEmpty) return;
    final r = await c.screen(paths);
    final taken = c.add(r.keep);
    if (r.duplicate) {
      AppToast.info(PhotosStrings.duplicate);
    } else if (taken < r.keep.length) {
      AppToast.info(PhotosStrings.overLimit);
    }
  }

  static Future<void> replaceFlow(
    BuildContext context,
    UserPhotosController c,
    int i,
  ) async {
    final target = c.items[i];
    final picked = await c.pickOnce(() => SlotPhotoPick.replace(context, lacksFace: c.lacksFace));
    if (picked == null) return;
    final path = picked.path;
    var at = c.items.indexOf(target);
    if (at < 0) return;
    final r = await c.screen([path], except: at, faceMissing: picked.noFace);
    at = c.items.indexOf(target);
    if (at < 0) return;
    if (r.duplicate) {
      AppToast.info(PhotosStrings.duplicate);
    } else {
      c.replaceAt(at, path);
    }
  }

  @visibleForTesting
  static Widget Function(PhotoItem)? imageOverride;

  static Widget imageOf(PhotoItem it) {
    final override = imageOverride;
    if (override != null) return override(it);
    final local = it.localPath;
    if (local != null)
      return Image.file(
        File(local),
        fit: BoxFit.cover,
        cacheWidth: 600,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const ColoredBox(color: ObLook.photoDisc),
      );
    final url = it.url;
    if (url == null) return const ColoredBox(color: ObLook.photoDisc);
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      memCacheWidth: 600,
      fadeInDuration: Duration.zero,
      placeholder: (_, _) => const ColoredBox(color: ObLook.photoDisc),
      errorWidget: (_, _, _) => const ColoredBox(color: ObLook.photoDisc),
    );
  }

  PhotoSlotState _state(int i, int n) => i < n
      ? PhotoSlotState.filled
      : (i == n ? PhotoSlotState.active : PhotoSlotState.disabled);

  @override
  Widget build(BuildContext context) {
    final rules = OnbGroupCard(
      children: [
        for (final r in PhotosStrings.rules)
          Padding(
            padding: DS.sym(h: 14, v: 11),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: DS.s(20),
                  height: DS.s(20),
                  margin: EdgeInsets.only(top: DS.s(1)),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: OnbLook.fill,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: DS.s(13),
                    color: Colors.white,
                  ),
                ),
                Gap.h(10),
                Expanded(
                  child: Text(
                    r,
                    style: Ink3D.text(
                      13,
                      FontWeight.w500,
                      Ink3D.title,
                      height: 1.35,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    return Obx(() {
      final c = controller;
      if (mode == PhotosMode.onboarding &&
          c.loadFailed.value &&
          !c.loaded.value) {
        return StateCard.error(
          title: UserPhotosStrings.couldNotLoad,
          actionLabel: PhotosStrings.tryAgain,
          onAction: c.load,
        );
      }
      // Picks made while the stored list is still loading would be replaced by it: wait for it.
      if (mode == PhotosMode.onboarding && c.loading.value && !c.loaded.value)
        return SkeletonBox(height: DS.s(240), borderRadius: DS.circular(26));
      final list = c.items.toList();
      final n = list.length;
      final busy = c.busy.value;
      final failed = c.failed.value;
      final progress = c.progress.value;
      final problems = [for (final it in list) c.problemOf(it)];
      final firstProblem = problems.nonNulls.firstOrNull;
      final showX = !busy && (mode == PhotosMode.onboarding || c.canRemove);
      Widget slot(int i, double side, {bool main = false}) {
        final state = _state(i, n);
        final it = state == PhotoSlotState.filled ? list[i] : null;
        final live = busy && (it?.isNew ?? false);
        final problem = it == null ? null : problems[i];
        return PhotoSlot(
          side: side,
          label: PhotosStrings.slot(i),
          sub: i == 0
              ? PhotosStrings.mainTag
              : (i == 2 ? PhotosStrings.optional : null),
          main: main,
          state: state,
          image: it == null ? null : imageOf(it),
          badge: showX ? PhotoBadge.close : PhotoBadge.none,
          fresh: mode == PhotosMode.manager && (it?.isNew ?? false),
          progress: live ? progress : null,
          bad: problem != null || (failed && (it?.isNew ?? false)),
          problem: problem,
          semantics: problem != null
              ? '${PhotosStrings.semSlot(i, true)}. $problem'
              : PhotosStrings.semSlot(i, it != null),
          badgeSemantics: PhotosStrings.semRemove(i),
          onBadge: () => c.removeAt(i),
          onTap: busy || state == PhotoSlotState.disabled
              ? null
              : () => state == PhotoSlotState.active
                    ? addFlow(context, c)
                    : (onTapFilled ?? (ctx, idx) => replaceFlow(ctx, c, idx))(
                        context,
                        i,
                      ),
        );
      }

      final String status;
      final Color statusColor;
      if (firstProblem != null) {
        status = firstProblem;
        statusColor = ObLook.bad;
      } else if (mode == PhotosMode.onboarding) {
        status = failed
            ? UserPhotosStrings.uploadFailed
            : PhotosStrings.added(n);
        statusColor = failed
            ? ObLook.bad
            : (n >= 2 ? ListingTone.forest.g2 : OnbLook.copy);
      } else {
        final replaced = c.replacedSlot;
        status = busy
            ? PhotosStrings.saving
            : failed
            ? UserPhotosStrings.uploadFailed
            : replaced != null
            ? PhotosStrings.willChange(replaced)
            : c.changed
            ? PhotosStrings.unsaved
            : PhotosStrings.ofThree(n);
        statusColor = failed
            ? ObLook.bad
            : (n >= 3 ? ListingTone.forest.g2 : OnbLook.copy);
      }
      final caption = mode == PhotosMode.manager && !busy && !failed
          ? (n >= UserPhotosController.min
                ? PhotosStrings.tapHint
                : PhotosStrings.needTwo)
          : null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          rules,
          Gap.v(18),
          LayoutBuilder(
            builder: (context, box) {
              final gap = DS.s(12);
              final small = (box.maxWidth - gap * 2) / 3;
              final big = small * 2 + gap;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  slot(0, big, main: true),
                  SizedBox(width: gap),
                  Column(
                    children: [
                      slot(1, small),
                      SizedBox(height: gap),
                      slot(2, small),
                    ],
                  ),
                ],
              );
            },
          ),
          Gap.v(16),
          Center(
            child: Semantics(
              liveRegion: true,
              container: true,
              child: Text(
                status,
                key: statusKey,
                style: Ink3D.text(
                  13,
                  FontWeight.w700,
                  statusColor,
                  letterSpacing: 0,
                ),
              ),
            ),
          ),
          if (caption != null)
            Padding(
              padding: EdgeInsets.only(top: DS.s(6)),
              child: Text(
                caption,
                key: captionKey,
                textAlign: TextAlign.center,
                style: OnbLook.captionStyle,
              ),
            ),
        ],
      );
    });
  }
}
