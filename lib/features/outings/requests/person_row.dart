import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../../widgets/verified_tick.dart';
import '../../buddy/shared/widgets/buddy_avatar.dart';
import '../models/outing_models.dart';

/// Row looks of the mock: `.rqc` (tinted, requests sheet 11), `.frw` (white card, V1 and N1b), `.mrow3` (plain, members C2 / C3).
enum PersonRowLook { tinted, card, plain, flat }

/// Text of a person line: the name only (age is never shown) and the home city with the active line.
abstract final class PersonLines {
  static String title(String name) => name.trim();

  static String sub(PersonLite p) => [if ((p.homeCity ?? '').isNotEmpty) p.homeCity!, if ((p.activeLine ?? '').isNotEmpty) p.activeLine!].join(', ');
}

/// One person row: avatar, title, sub line, optional chips, trailing actions. The trailing actions move under the text
/// below 360 dp or above text scale 1.15 (R-U31), so nothing is ever clipped.
class OutingPersonRow extends StatelessWidget {
  const OutingPersonRow({
    super.key,
    required this.initial,
    required this.seed,
    this.photoUrl,
    required this.title,
    this.sub,
    this.chips = const [],
    this.trailing,
    this.look = PersonRowLook.tinted,
    this.onTap,
    this.semanticsLabel,
    this.below,
    this.verified = false,
  });

  final bool verified;

  /// Full width actions under the person; only the person above them opens [onTap].
  final Widget? below;
  final String initial;
  final String seed;
  final String? photoUrl;
  final String title;
  final String? sub;
  final List<Widget> chips;
  final Widget? trailing;
  final PersonRowLook look;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  static bool wraps(BuildContext context) => MediaQuery.sizeOf(context).width < 360 || MediaQuery.textScalerOf(context).scale(10) > 11.5;

  BoxDecoration? get _box => switch (look) {
        PersonRowLook.tinted => BoxDecoration(color: OutingRowLook.tint, borderRadius: DS.circular(18)),
        PersonRowLook.card => BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(20), boxShadow: OutingRowLook.cardShadow),
        PersonRowLook.plain || PersonRowLook.flat => null,
      };

  EdgeInsets get _pad => switch (look) {
        PersonRowLook.plain => DS.sym(h: 4, v: 10),
        _ => DS.sym(h: 14, v: 12),
      };

  @override
  Widget build(BuildContext context) {
    final wrap = trailing != null && wraps(context);
    final name = Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w700, Ink3D.title, letterSpacing: 0));
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (verified)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: name),
              Gap.h(6),
              const VerifiedTick(size: 16),
            ],
          )
        else
          name,
        if ((sub ?? '').isNotEmpty) Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(12.5, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
        if (chips.isNotEmpty) ...[Gap.v(4), Wrap(spacing: DS.s(6), runSpacing: DS.s(4), children: chips)],
      ],
    );
    final head = Row(
      children: [
        ExcludeSemantics(child: BuddyAvatar(initial: initial, seed: seed, photoUrl: photoUrl)),
        Gap.h(12),
        Expanded(child: text),
        if (trailing != null && !wrap) ...[Gap.h(8), trailing!],
      ],
    );
    final body = wrap
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [head, Gap.v(10), Align(alignment: Alignment.centerRight, child: trailing!)])
        : head;
    final label = semanticsLabel ?? [title, if ((sub ?? '').isNotEmpty) sub!].join('. ');
    final under = below;
    if (under != null) {
      return Container(
        padding: _pad,
        decoration: _box,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(container: true, label: label, child: onTap == null ? body : Tap3D(onTap: onTap, child: body)),
            Gap.v(12),
            under,
          ],
        ),
      );
    }
    final row = Container(padding: _pad, decoration: _box, child: body);
    return Semantics(
      container: true,
      label: label,
      child: onTap == null ? row : Tap3D(onTap: onTap, child: row),
    );
  }
}

/// Small pill buttons of the mock rows (`.ab .dc` Decline, `.ab .ac` Accept, `.pill` Unban, `.rm` Remove).
enum RowPillKind { light, gradient, outline, dangerText }

class OutingRowPill extends StatelessWidget {
  const OutingRowPill({super.key, required this.label, required this.onTap, this.kind = RowPillKind.gradient, this.tone, this.busy = false});

  final String label;
  final VoidCallback? onTap;
  final RowPillKind kind;
  final ListingTone? tone;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = tone ?? ListingTone.indigo;
    final fg = switch (kind) {
      RowPillKind.light => OutingRowLook.lightInk,
      RowPillKind.gradient => DesignColors.onPrimary,
      RowPillKind.outline => t.text,
      RowPillKind.dangerText => OutingRowLook.danger,
    };
    final deco = switch (kind) {
      RowPillKind.light => BoxDecoration(color: OutingRowLook.lightFill, borderRadius: DS.circular(18)),
      RowPillKind.gradient => BoxDecoration(gradient: t.gradient, borderRadius: DS.circular(18), boxShadow: OutingRowLook.pillGlow(t)),
      RowPillKind.outline => BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(18), border: Border.all(color: t.g2, width: DS.s(1.5))),
      RowPillKind.dangerText => BoxDecoration(color: DesignColors.surface, borderRadius: DS.circular(22), border: Border.all(color: OutingRowLook.dangerLine, width: DS.s(1.5))),
    };
    final enabled = onTap != null && !busy;
    return Tap3D(
      onTap: enabled ? onTap : null,
      label: label,
      exclude: true,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: DS.s(44)),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: DS.sym(h: 14, v: kind == RowPillKind.dangerText ? 11 : 8),
            decoration: deco,
            child: busy
                ? SizedBox(width: DS.s(14), height: DS.s(14), child: CircularProgressIndicator(strokeWidth: DS.s(2), color: fg))
                : Text(label, maxLines: 1, style: Ink3D.text(13, FontWeight.w700, fg, letterSpacing: 0)),
          ),
        ),
      ),
    );
  }
}

/// Small chip on a row: "Friend", "via link", "Admin".
class OutingRowChip extends StatelessWidget {
  const OutingRowChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: DS.sym(h: 10, v: 3),
        decoration: BoxDecoration(color: OutingRowLook.lightFill, borderRadius: DS.circular(12)),
        child: Text(label, maxLines: 1, style: Ink3D.text(12, FontWeight.w700, ListingTone.indigo.text, letterSpacing: 0)),
      );
}

/// Raw colours of the request, member and invite rows (mock CSS of frames 11, C2, C3, V1, N1b).
abstract final class OutingRowLook {
  static const Color tint = Color(0xFFF7F8FD);
  static const Color lightFill = Color(0xFFEEF0FB);
  static const Color lightInk = Color(0xFF5E6E75);
  static const Color danger = Color(0xFFC23B45);
  static const Color dangerLine = Color(0xFFE9B3B7);
  static List<BoxShadow> get cardShadow => DS.shadows(const [BoxShadow(color: Color(0x1A3C4696), offset: Offset(0, 5), blurRadius: 14)]);
  static List<BoxShadow> pillGlow(ListingTone t) => DS.shadows([BoxShadow(color: t.g2.withValues(alpha: Alpha.v30), offset: const Offset(0, 5), blurRadius: 10)]);
}
