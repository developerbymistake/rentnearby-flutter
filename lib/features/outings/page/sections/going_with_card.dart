import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../social/shared/widgets/social_avatar_stack.dart';
import '../../list/outing_format.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import '../outing_page_strings.dart';
import 'outing_cover.dart';
import 'outing_section_card.dart';

/// "Going with" / "Going" (mock 10b, E11): avatars, "3 going · 4 seats left", Invite pill for the owner, and for a plan
/// the red requests row inside the card (an event shows it under the card, see [RequestsRow]).
class GoingWithCard extends StatelessWidget {
  const GoingWithCard({super.key, required this.page, this.onInvite, this.onRequests, this.onMembers, this.requestsAnchor});

  final OutingPage page;
  final VoidCallback? onInvite;
  final VoidCallback? onRequests;
  final Key? requestsAnchor;

  /// Opens "Who's going"; null for a viewer the server gives no member list.
  final VoidCallback? onMembers;

  static const Key inviteKey = ValueKey('outing_going_invite');
  static const Key membersKey = ValueKey('outing_going_members');

  @override
  Widget build(BuildContext context) {
    final o = page.card;
    final preview = page.goingPreview;
    final line = OutingFormat.goingLine(o);
    final shown = preview.length > CoverFaces.maxFaces ? CoverFaces.maxFaces : preview.length;
    final more = shown == 0 ? 0 : o.goingCount - shown;
    final row = Row(
      children: [
        if (preview.isNotEmpty) ...[
          SocialAvatarStack(
            photoUrls: [for (final p in preview) p.photoUrl ?? ''],
            initials: [for (final p in preview) p.initial],
            size: 36,
          ),
          if (more > 0) ...[Gap.h(4), MoreFaces(count: more)],
          Gap.h(10),
        ],
        Expanded(child: Text(line, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0))),
        if (onMembers != null) Icon(Icons.chevron_right_rounded, size: DS.s(22), color: Ink3D.hint),
      ],
    );
    return OutingSectionCard(
      title: OutingStrings.goingWith(o.kind),
      action: onInvite == null
          ? null
          : OutingPill(key: inviteKey, label: OutingStrings.invite, icon: Icons.add_rounded, tone: OutingLook.tone(o.kind), onTap: onInvite),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onMembers == null)
            Semantics(label: line, excludeSemantics: true, child: row)
          else
            Tap3D(
              key: membersKey,
              onTap: onMembers,
              label: line,
              exclude: true,
              child: ConstrainedBox(constraints: BoxConstraints(minHeight: DS.s(44)), child: row),
            ),
          if (onRequests != null && !o.isEvent) ...[Gap.v(12), KeyedSubtree(key: requestsAnchor, child: RequestsRow(count: page.waitingRequests, onTap: onRequests!))],
        ],
      ),
    );
  }
}

/// Requests row of the owner: red while requests wait (mock `.rqrow`), a quiet line at 0. [standalone] = outside a card.
class RequestsRow extends StatelessWidget {
  const RequestsRow({super.key, required this.count, required this.onTap, this.standalone = false});

  final int count;
  final VoidCallback onTap;
  final bool standalone;

  static const Key rowKey = ValueKey('outing_requests_row');

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return _none();
    final ink = OutingLook.requestsInk;
    final label = OutingStrings.requestsCount(count);
    return Semantics(
      key: rowKey,
      button: true,
      label: '$label. ${OutingStrings.review}',
      excludeSemantics: true,
      child: Tap3D(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: DS.s(44)),
          padding: DS.sym(h: 14, v: 11),
          decoration: BoxDecoration(color: OutingLook.requestsFill, borderRadius: DS.circular(14)),
          child: Row(
            children: [
              Icon(Icons.assignment_rounded, size: DS.s(18), color: ink),
              Gap.h(8),
              Expanded(child: Text(label, style: Ink3D.text(14, FontWeight.w700, ink, letterSpacing: 0))),
              Text(OutingStrings.review, style: Ink3D.text(14, FontWeight.w700, ink, letterSpacing: 0)),
              Icon(Icons.chevron_right_rounded, size: DS.s(20), color: ink),
            ],
          ),
        ),
      ),
    );
  }

  Widget _none() => Semantics(
        key: rowKey,
        button: true,
        label: OutingPageStrings.noRequestsYet,
        excludeSemantics: true,
        child: Tap3D(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: DS.s(44)),
            alignment: Alignment.centerLeft,
            padding: DS.sym(h: 14, v: 11),
            decoration: BoxDecoration(
              color: standalone ? Colors.white : Form3D.fillOff,
              borderRadius: DS.circular(14),
              boxShadow: standalone ? OutingLook.sectionShadow : null,
            ),
            child: Text(OutingPageStrings.noRequestsYet, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
          ),
        ),
      );
}
