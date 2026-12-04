part of '../profile_screen.dart';

/// Owner profile cover (approved Option A look): header, own photo or initial, name and phone. No level, age or counts.
class _OwnerCover extends StatelessWidget {
  const _OwnerCover({super.key, required this.auth, required this.photo, required this.title, required this.onEditName});

  final AuthController auth;
  final ProfilePhotoController photo;
  final String Function() title;
  final VoidCallback onEditName;

  /// Grows with large text so the header and a long name never meet.
  static double heightOf(BuildContext context) {
    final grow = math.max(0.0, MediaQuery.textScalerOf(context).scale(14) / 14 - 1);
    return DS.s(ProfileLook.coverHeight, scaled: false) + grow * DS.s(180, scaled: false);
  }

  Widget _fallback(String name) {
    final initial = name.trim().isEmpty ? '' : name.trim().characters.first.toUpperCase();
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: ProfileLook.coverGradient),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: ProfileLook.coverGlow),
        child: Center(
          child: ExcludeSemantics(
            child: initial.isEmpty
                ? ClipOval(child: Image.asset('assets/images/design/images/userImage.webp', width: DS.s(96), height: DS.s(96), fit: BoxFit.cover))
                : SizedBox(
                    height: DS.s(120, scaled: false),
                    child: FittedBox(
                      child: Text(initial,
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: Ink3D.text(52, FontWeight.w700, DesignColors.onPrimary.withValues(alpha: Alpha.v92), letterSpacing: 0)),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // Local file while busy, else the stored picture, else the blue cover with the initial. A tap changes the photo.
  Widget _picture() {
    return LayoutBuilder(builder: (context, box) {
      final decode = ProfileAvatar.decodeWidth(box.maxWidth, MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0);
      return Obx(() {
        final name = auth.profileName.value;
        final busy = photo.busy.value;
        final local = busy ? photo.localPath.value : null;
        final src = ProfileAvatar.usable(auth.user.value?.profilePhotoUrl);
        final hold = photo.placeholderPath;
        Widget file(String path) => Image.file(File(path), fit: BoxFit.cover, cacheWidth: decode, gaplessPlayback: true, errorBuilder: (_, _, _) => _fallback(name));
        final Widget image;
        if (local != null) {
          image = file(local);
        } else if (src != null) {
          image = CachedNetworkImage(
            imageUrl: src,
            fit: BoxFit.cover,
            memCacheWidth: decode,
            fadeInDuration: ProfileAvatar.fadeIn,
            placeholder: (_, _) => hold != null ? file(hold) : _fallback(name),
            errorWidget: (_, _, _) => _fallback(name),
          );
        } else {
          image = _fallback(name);
        }
        final VoidCallback? change = busy ? null : () => photo.change(context);
        return Semantics(
          container: true,
          button: true,
          enabled: !busy,
          label: ProfilePhotoStrings.semChangePhoto,
          onTap: change,
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: change,
            child: Stack(
              fit: StackFit.expand,
              children: [
                image,
                if (local != null || src != null) const DecoratedBox(decoration: BoxDecoration(gradient: ProfileLook.photoShade)),
                if (busy) ...[
                  const ColoredBox(color: DesignColors.scrim),
                  const Center(child: CircularProgressIndicator(color: DesignColors.onPrimary, strokeCap: StrokeCap.round)),
                ],
              ],
            ),
          ),
        );
      });
    });
  }

  Widget _round(IconData icon, Color color) => Container(
        width: DS.s(KitMetrics.touch, scaled: false),
        height: DS.s(KitMetrics.touch, scaled: false),
        decoration: BoxDecoration(color: DesignColors.onPrimary, shape: BoxShape.circle, boxShadow: DS.shadows(Ink3D.whiteBtn)),
        child: Icon(icon, size: DS.s(20), color: color),
      );

  /// The photo button: a tap falls through to the picture; after a failed upload it sends the same file again.
  Widget _photoButton() => Obx(() {
        final busy = photo.busy.value;
        final failed = photo.failed.value && photo.localPath.value != null;
        if (failed) {
          return Semantics(
            key: ProfileScreen.photoButtonKey,
            container: true,
            button: true,
            label: ProfilePhotoStrings.semRetryUpload,
            onTap: photo.retryChange,
            excludeSemantics: true,
            child: PressScale(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: photo.retryChange,
                child: _round(Icons.refresh_rounded, ListingTone.coral.g2),
              ),
            ),
          );
        }
        return IgnorePointer(
          key: ProfileScreen.photoButtonKey,
          child: ExcludeSemantics(
            child: Opacity(opacity: busy ? Alpha.v45 : 1, child: _round(Icons.edit_rounded, ListingTone.indigo.g2)),
          ),
        );
      });

  Widget _identity() => Obx(() {
        final name = auth.profileName.value.trim();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(child: IgnorePointer(child: _HeroName(name.isNotEmpty ? name : 'Your Profile'))),
                Semantics(
                  button: true,
                  label: ProfilePhotoStrings.semEditName,
                  onTap: onEditName,
                  excludeSemantics: true,
                  child: PressScale(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onEditName,
                      child: SizedBox(
                        width: KitMetrics.touch,
                        height: DS.s(30),
                        child: Padding(
                          padding: EdgeInsets.only(left: DS.gh(8)),
                          child: Align(alignment: Alignment.centerLeft, child: ProfileRoundButton(icon: Icons.edit_rounded, color: ListingTone.indigo.g2)),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Gap.v(4),
            IgnorePointer(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('+91 ${auth.profilePhone.value}', maxLines: 1, style: Ink3D.text(14, FontWeight.w400, DesignColors.onPrimary.withValues(alpha: Alpha.v92))),
              ),
            ),
          ],
        );
      });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _picture(),
        DefaultTextStyle.merge(
          style: const TextStyle(shadows: ProfileLook.coverTextShadow),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Obx(() => TabHeader(title: title(), subtitle: 'Your account', color: Colors.transparent, onDark: true)),
              Padding(
                padding: EdgeInsets.fromLTRB(DS.s(18), 0, DS.s(18), DS.s(ProfileLook.statsOverlap) + DS.gv(14)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: _identity()),
                    Gap.h(12),
                    _photoButton(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
