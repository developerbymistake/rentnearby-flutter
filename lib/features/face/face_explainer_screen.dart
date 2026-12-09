import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../design/design.dart';
import 'face_screen_kit.dart';
import 'face_strings.dart';

/// Before the check: what to do, the notice, Start. Permissions are asked only after Start.
class FaceExplainerScreen extends StatefulWidget {
  const FaceExplainerScreen({
    super.key,
    required this.onStart,
    required this.onBack,
    required this.onPrivacy,
    this.busy = false,
  });

  final VoidCallback onStart;
  final VoidCallback onBack;
  final VoidCallback onPrivacy;
  final bool busy;

  static const Key privacyKey = ValueKey('face_privacy_link');

  @override
  State<FaceExplainerScreen> createState() => _FaceExplainerScreenState();
}

class _FaceExplainerScreenState extends State<FaceExplainerScreen> {
  late final TapGestureRecognizer _tap = TapGestureRecognizer()
    ..onTap = widget.onPrivacy;

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caption = OnbLook.captionStyle.copyWith(height: 1.4);
    return FaceHero(
      art: ListingArt.shield,
      heroTop: 264,
      title: FaceStrings.explainerTitle,
      sub: FaceStrings.explainerSub,
      onBack: widget.onBack,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Gap.v(6),
          const OnbGroupCard(
            children: [
              FaceTipRow(
                art: ListingArt.camera,
                title: FaceStrings.tipFaceTitle,
                line: FaceStrings.tipFaceLine,
              ),
              FaceTipRow(
                art: ListingArt.bulb,
                title: FaceStrings.tipLightTitle,
                line: FaceStrings.tipLightLine,
              ),
              FaceTipRow(
                art: ListingArt.profileViews,
                title: FaceStrings.tipLookTitle,
                line: FaceStrings.tipLookLine,
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(
              top: DS.s(20),
              left: DS.s(2),
              right: DS.s(2),
            ),
            child: Text(FaceStrings.guidelines, style: caption),
          ),
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.only(
              bottom: DS.s(12),
              left: DS.s(22),
              right: DS.s(22),
            ),
            child: Text.rich(
              TextSpan(
                style: caption,
                children: [
                  const TextSpan(text: FaceStrings.noticeBefore),
                  TextSpan(
                    text: FaceStrings.noticeLink,
                    recognizer: _tap,
                    style: Ink3D.text(
                      11,
                      FontWeight.w600,
                      OnbLook.navy,
                      height: 1.4,
                      letterSpacing: 0,
                    ),
                  ),
                  const TextSpan(text: FaceStrings.noticeAfter),
                ],
              ),
            ),
          ),
          OnbBottom(
            label: FaceStrings.start,
            onTap: widget.onStart,
            loading: widget.busy,
          ),
        ],
      ),
    );
  }
}
