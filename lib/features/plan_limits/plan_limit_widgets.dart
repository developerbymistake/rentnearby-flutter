import 'package:flutter/material.dart';

import '../../design/design.dart';
import 'plan_limit_look.dart';

enum NoteIcon { lock, warn, info }

IconData _icon(NoteIcon i) => switch (i) {
      NoteIcon.lock => Icons.lock_rounded,
      NoteIcon.warn => Icons.warning_amber_rounded,
      NoteIcon.info => Icons.info_outline_rounded,
    };

/// The tinted note of the frames (`.warnb`): icon, text, optional text actions under it.
class PlanNoteBox extends StatelessWidget {
  const PlanNoteBox({super.key, required this.text, required this.tone, this.icon = NoteIcon.warn, this.showIcon = true, this.actions = const [], this.margin});

  final String text;
  final PlanNoteTone tone;
  final NoteIcon icon;
  final bool showIcon;
  final List<(String, VoidCallback?)> actions;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    final ink = PlanLimitLook.noteInk(tone);
    return Container(
      margin: margin ?? DS.insets(l: 20, t: 12, r: 20),
      padding: DS.insets(l: 14, t: 12, r: 14, b: 12),
      decoration: BoxDecoration(color: PlanLimitLook.noteFill(tone), borderRadius: DS.circular(18)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showIcon) ...[
            Padding(padding: DS.insets(t: 1), child: ExcludeSemantics(child: Icon(_icon(icon), size: DS.s(18), color: ink))),
            Gap.h(10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(text, style: Ink3D.text(13.5, FontWeight.w400, ink, height: 1.45, letterSpacing: 0)),
                if (actions.isNotEmpty)
                  Padding(
                    padding: DS.insets(t: 4),
                    child: Wrap(spacing: DS.s(18), children: [for (final a in actions) PlanTextAction(label: a.$1, onTap: a.$2)]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One-line strip with one action (`.strip`, frame L8).
class PlanStripRow extends StatelessWidget {
  const PlanStripRow({super.key, required this.text, required this.action, required this.tone, this.onTap, this.margin});

  final String text;
  final String action;
  final PlanNoteTone tone;
  final VoidCallback? onTap;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    final ink = PlanLimitLook.noteInk(tone);
    return Padding(
      padding: margin ?? DS.insets(l: 20, t: 12, r: 20),
      child: Tap3D(
        onTap: onTap,
        label: '$text. $action',
        exclude: true,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(44)),
          padding: DS.insets(l: 14, t: 12, r: 14, b: 12),
          decoration: BoxDecoration(color: PlanLimitLook.noteFill(tone), borderRadius: DS.circular(16)),
          child: Row(
            children: [
              Expanded(child: Text(text, style: Ink3D.text(13.5, FontWeight.w400, ink, height: 1.4, letterSpacing: 0))),
              Gap.h(10),
              PlanPillLabel(label: action, color: PlanLimitLook.stripAction(tone)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The white pill drawn on a strip or locked card; the tap belongs to its parent.
class PlanPillLabel extends StatelessWidget {
  const PlanPillLabel({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 14, v: 7),
        decoration: BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(16)),
        child: Text(label, style: Ink3D.text(13, FontWeight.w700, color, letterSpacing: 0)),
      );
}

/// The grey locked card (L6): text, then white pill buttons side by side.
class PlanLockedBox extends StatelessWidget {
  const PlanLockedBox({super.key, required this.text, required this.actions, this.margin});

  final String text;
  final List<(String, Color, VoidCallback)> actions;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin ?? DS.insets(l: 20, t: 12, r: 20),
        padding: DS.insets(l: 14, t: 12, r: 14, b: 6),
        decoration: BoxDecoration(color: PlanLimitLook.noteFill(PlanNoteTone.grey), borderRadius: DS.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: Ink3D.text(13.5, FontWeight.w400, PlanLimitLook.noteInk(PlanNoteTone.grey), height: 1.45, letterSpacing: 0)),
            Wrap(
              spacing: DS.s(8),
              children: [
                for (final a in actions)
                  Tap3D(
                    onTap: a.$3,
                    label: a.$1,
                    exclude: true,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: DS.s(44)),
                      child: Align(widthFactor: 1, heightFactor: 1, child: PlanPillLabel(label: a.$1, color: a.$2)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
}

/// Blue text action (`.cta2`, `.lnk`): as wide as its text, 44 dp touch height.
class PlanTextAction extends StatelessWidget {
  const PlanTextAction({super.key, required this.label, required this.onTap, this.color});

  final String label;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: label,
        exclude: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: DS.s(44)),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            heightFactor: 1,
            child: Text(label, style: Ink3D.text(13, FontWeight.w700, color ?? PlanLimitLook.link, letterSpacing: 0)),
          ),
        ),
      );
}

/// Small white or tinted pill on a coloured card (`.ac2 span`): as wide as its text.
class PlanCardPill extends StatelessWidget {
  const PlanCardPill({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tap3D(
        onTap: onTap,
        label: label,
        exclude: true,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(32)),
          padding: DS.sym(h: 14, v: 6),
          decoration: BoxDecoration(color: PlanLimitLook.onDark, borderRadius: DS.circular(14)),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(label, style: Ink3D.text(12.5, FontWeight.w700, Colors.white, letterSpacing: 0)),
          ),
        ),
      );
}
