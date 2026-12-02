import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../sections/outing_cover.dart';

/// X1: one neutral screen for every 404 (deleted, hidden, private, blocked, removed). "You were removed" when the
/// viewer was a member the last time the page was seen on this phone.
class OutingNotAvailable extends StatelessWidget {
  const OutingNotAvailable({super.key, required this.kind, required this.removed, required this.onBack});

  final OutingKind kind;
  final bool removed;
  final VoidCallback onBack;

  static const Key viewKey = ValueKey('outing_not_available');

  @override
  Widget build(BuildContext context) {
    final tone = OutingLook.tone(kind);
    return Column(
      key: viewKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlowHeader(tone: tone, title: '', onBack: onBack),
        Expanded(
          child: SingleChildScrollView(
            padding: DS.gapInsets(l: 30, t: 120, r: 30, b: 24),
            child: Column(
              children: [
                ExcludeSemantics(child: Art3D(asset: ListingArt.locked, size: 118, shadowOffset: const Offset(5, 8), shadowBlur: 6, shadowAlpha: 0.22)),
                Gap.v(10),
                Semantics(
                  header: true,
                  child: Text(
                    removed ? OutingStrings.removedFrom(kind) : OutingStrings.notAvailableTitle(kind),
                    textAlign: TextAlign.center,
                    style: Ink3D.text(20, FontWeight.w700, Ink3D.title, letterSpacing: 0),
                  ),
                ),
                Gap.v(6),
                Text(OutingStrings.notAvailableLine, textAlign: TextAlign.center, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, height: 1.5, letterSpacing: 0)),
              ],
            ),
          ),
        ),
        PinnedFooter(child: FlowCta(label: OutingStrings.back, onNext: onBack, tone: tone)),
      ],
    );
  }
}

/// X2: one line on top of the saved copy (mock `.offb`).
class OutingOfflineStrip extends StatelessWidget {
  const OutingOfflineStrip({super.key, required this.kind});

  final OutingKind kind;

  static const Key stripKey = ValueKey('outing_offline_strip');

  @override
  Widget build(BuildContext context) => Semantics(
        key: stripKey,
        liveRegion: true,
        child: Container(
          width: double.infinity,
          color: ListingPalette.sunrise.tint,
          padding: EdgeInsets.fromLTRB(DS.s(18), MediaQuery.paddingOf(context).top + DS.s(6), DS.s(18), DS.s(8)),
          child: Text(OutingStrings.offlineCopy(kind), textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, ListingPalette.sunrise.text, letterSpacing: 0)),
        ),
      );
}

/// X3: grey blocks where the real page draws its cover, title and cards; no spinner, no layout jump.
class OutingPageSkeleton extends StatelessWidget {
  const OutingPageSkeleton({super.key, required this.coverHeight});

  final double coverHeight;

  static const Key viewKey = ValueKey('outing_page_skeleton');

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        key: viewKey,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Stack(
            children: [
              OutingCover(kind: OutingKind.plan, height: coverHeight, muted: true),
              Container(
                margin: EdgeInsets.only(top: coverHeight - DS.s(28)),
                padding: DS.insets(l: 18, t: 26, r: 18),
                decoration: BoxDecoration(color: DesignColors.brandTint, borderRadius: DS.br(BorderRadius.vertical(top: Radius.circular(OutingLook.sheetRadius)))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(widthFactor: 0.6, child: SkeletonBox(height: DS.s(30), borderRadius: DS.circular(12))),
                    Gap.v(16),
                    SkeletonBox(height: DS.s(150), borderRadius: DS.circular(OutingLook.sectionRadius)),
                    Gap.v(14),
                    SkeletonBox(height: DS.s(120), borderRadius: DS.circular(OutingLook.sectionRadius)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// X5: the note under Details once the plan has ended (mock `.warnb.y`).
class OutingEndedNote extends StatelessWidget {
  const OutingEndedNote({super.key, required this.kind, required this.endedOn});

  final OutingKind kind;
  final String endedOn;

  static const Key noteKey = ValueKey('outing_ended_note');

  @override
  Widget build(BuildContext context) {
    final p = ListingPalette.sunrise;
    return Container(
      key: noteKey,
      margin: DS.gapInsets(b: 14),
      padding: DS.sym(h: 14, v: 12),
      decoration: BoxDecoration(color: p.tint, borderRadius: DS.circular(18)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.check_rounded, size: DS.s(18), color: p.text),
          Gap.h(10),
          Expanded(
            child: Text(
              endedOn.isEmpty ? OutingStrings.hasEnded(kind) : OutingStrings.endedOn(kind, endedOn),
              style: Ink3D.text(13.5, FontWeight.w400, p.text, height: 1.45, letterSpacing: 0),
            ),
          ),
        ],
      ),
    );
  }
}
