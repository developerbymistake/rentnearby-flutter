import 'package:flutter/material.dart';

import '../../../../design/design.dart';
import '../../../social/shared/widgets/social_avatar_stack.dart';
import '../../list/outing_format.dart';
import '../../models/outing_models.dart';
import '../../outing_look.dart';
import '../../outing_strings.dart';
import 'outing_section_card.dart';

/// "Going with" / "Going" (mock 10b, E11): avatars, "3 going · 4 seats left", Invite pill for the owner, and for a plan
/// the red requests row inside the card (an event shows it under the card, see [RequestsRow]).
class GoingWithCard extends StatelessWidget {
  const GoingWithCard({super.key, required this.page, this.onInvite, this.onRequests});

  final OutingPage page;
  final VoidCallback? onInvite;
  final VoidCallback? onRequests;

  static const Key inviteKey = ValueKey('outing_going_invite');

  @override
  Widget build(BuildContext context) {
    final o = page.card;
    final preview = page.goingPreview;
    final line = OutingFormat.goingLine(o);
    return OutingSectionCard(
      title: OutingStrings.goingWith(o.kind),
      action: onInvite == null
          ? null
          : OutingPill(key: inviteKey, label: OutingStrings.invite, icon: Icons.add_rounded, tone: OutingLook.tone(o.kind), onTap: onInvite),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: line,
            excludeSemantics: true,
            child: Row(
              children: [
                if (preview.isNotEmpty) ...[
                  SocialAvatarStack(
                    photoUrls: [for (final p in preview) p.photoUrl ?? ''],
                    initials: [for (final p in preview) p.initial],
                    size: 36,
                  ),
                  Gap.h(10),
                ],
                Expanded(child: Text(line, style: Ink3D.text(14, FontWeight.w400, Ink3D.sub, letterSpacing: 0))),
              ],
            ),
          ),
          if (onRequests != null && !o.isEvent) ...[Gap.v(12), RequestsRow(count: page.waitingRequests, onTap: onRequests!)],
        ],
      ),
    );
  }
}

/// Red requests row (mock `.rqrow`): only for the owner and only while requests wait.
class RequestsRow extends StatelessWidget {
  const RequestsRow({super.key, required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  static const Key rowKey = ValueKey('outing_requests_row');

  @override
  Widget build(BuildContext context) {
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
}
