import 'package:flutter/material.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/design/extra/ext_jobs.dart';

class JobFilterChip extends StatelessWidget {
  const JobFilterChip({super.key, required this.art, required this.label, required this.selected, required this.onTap});

  final String art;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = JobsLook.page;
    final ink = selected ? DesignColors.textInverse : tone.text;
    return Tap3D(
      onTap: onTap,
      label: label,
      selected: selected,
      exclude: true,
      child: Container(
        constraints: BoxConstraints(minHeight: DS.s(42)),
        padding: DS.sym(h: 12),
        decoration: BoxDecoration(
          borderRadius: DS.circular(22),
          gradient: selected ? tone.gradient : null,
          color: selected ? null : DesignColors.surface,
          boxShadow: selected ? JobsLook.toneGlow(tone) : JobsLook.pill,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Art3D(asset: art, size: 20, shadowBlur: 2, shadowOffset: const Offset(1, 2)),
            Gap.h(6),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: DS.s(170)),
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w700, ink, letterSpacing: 0)),
            ),
            Gap.h(4),
            Icon(Icons.keyboard_arrow_down_rounded, size: DS.s(18), color: ink),
          ],
        ),
      ),
    );
  }
}

class JobFeedCard extends StatelessWidget {
  const JobFeedCard({
    super.key,
    required this.title,
    required this.roleLabel,
    required this.postedAgo,
    required this.place,
    required this.tags,
    required this.salary,
    required this.onTap,
    this.salaryUnit = '',
    this.label,
    this.labelNote,
  });

  final String title;
  final String roleLabel;
  final String postedAgo;
  final String place;
  final List<String> tags;
  final String salary;
  final String salaryUnit;
  final String? label;
  final String? labelNote;
  final VoidCallback onTap;

  Widget _tag(String text, Color fill, Color ink) => Container(
        padding: DS.sym(h: 12, v: 4),
        decoration: BoxDecoration(color: fill, borderRadius: DS.circular(14)),
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: Ink3D.text(12, FontWeight.w600, ink, letterSpacing: 0)),
      );

  @override
  Widget build(BuildContext context) {
    final tone = JobsLook.page;
    final where = label;
    final note = labelNote;
    return PlainCard(
      onTap: onTap,
      padding: DS.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: roleLabel.isEmpty ? const SizedBox.shrink() : _tag(roleLabel, DesignColors.brandTint, tone.text),
                ),
              ),
              Gap.h(8),
              Text(postedAgo, maxLines: 1, style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
            ],
          ),
          Gap.v(10),
          Row(
            children: [
              const ExcludeSemantics(child: Art3D(asset: ListingArt.luggage, size: 52, shadowBlur: 3, shadowOffset: Offset(2, 4), shadowAlpha: 0.25)),
              Gap.h(14),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(17, FontWeight.w700, Ink3D.title, height: 1.25, letterSpacing: 0)),
                    if (place.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: DS.s(2)),
                        child: Text(place, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.35)),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (tags.isNotEmpty)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(10)),
              child: Wrap(
                spacing: DS.gh(8),
                runSpacing: DS.gv(6),
                children: [for (final t in tags) _tag(t, DesignColors.scaffold, Ink3D.title)],
              ),
            ),
          if (where != null)
            Padding(
              padding: EdgeInsets.only(top: DS.gv(10)),
              child: Text(where, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.4)),
            ),
          if (note != null)
            Text(note, style: Ink3D.text(13, FontWeight.w400, Ink3D.sub, letterSpacing: 0, height: 1.4)),
          Gap.v(8),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: salary),
                      if (salaryUnit.isNotEmpty) TextSpan(text: ' $salaryUnit', style: Ink3D.text(12, FontWeight.w500, Ink3D.grey, letterSpacing: 0)),
                    ]),
                    maxLines: 1,
                    softWrap: false,
                    style: Ink3D.text(19, FontWeight.w700, tone.text, letterSpacing: 0),
                  ),
                ),
              ),
              Gap.h(12),
              Container(
                width: DS.s(42),
                height: DS.s(42),
                decoration: BoxDecoration(color: DesignColors.surface, shape: BoxShape.circle, boxShadow: JobsLook.pill),
                child: Icon(Icons.arrow_forward_rounded, size: DS.s(22), color: tone.text),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class JobFeedSkeleton extends StatelessWidget {
  const JobFeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: PlainCard(
          padding: DS.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: DS.s(90), height: DS.s(18), radius: DS.radius(9)),
              Gap.v(14),
              SkeletonBox(height: DS.s(52), radius: DS.radius(14)),
              Gap.v(14),
              SkeletonBox(width: DS.s(150), height: DS.s(26), radius: DS.radius(9)),
            ],
          ),
        ),
      );
}
