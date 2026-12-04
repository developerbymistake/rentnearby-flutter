import 'package:flutter/material.dart';

import '../../../design/design.dart';
import '../../buddy/sharing/data/trip_members_api.dart';
import '../../buddy/sharing/sharing_deps.dart';
import '../../buddy/sharing/sharing_strings.dart';
import '../../buddy/shared/buddy_result.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';

/// C2 remove confirm: "Remove {first}? / They leave the plan and cannot ask to join again." The expense share line of the
/// old dialog stays (the member keeps a share of the trip expenses).
class RemoveMemberDialog extends StatefulWidget {
  const RemoveMemberDialog({super.key, required this.tripId, required this.userId, required this.name, required this.kind, this.api});

  final String tripId;
  final String userId;
  final String name;
  final OutingKind kind;
  final TripMembersApi? api;

  static const Key confirmKey = ValueKey('remove_member_confirm');

  static Future<bool> ask(BuildContext context, {required String tripId, required String userId, required String name, required OutingKind kind, TripMembersApi? api}) async =>
      await Dialog3D.show<bool>(context, builder: (_) => RemoveMemberDialog(tripId: tripId, userId: userId, name: name, kind: kind, api: api)) == true;

  @override
  State<RemoveMemberDialog> createState() => _RemoveMemberDialogState();
}

class _RemoveMemberDialogState extends State<RemoveMemberDialog> {
  late final TripMembersApi _api = widget.api ?? SharingDeps.members;
  int? _shares;

  @override
  void initState() {
    super.initState();
    _loadShares();
  }

  Future<void> _loadShares() async {
    final r = await _api.expenseCount(widget.tripId, widget.userId);
    if (mounted) setState(() => _shares = r is BuddyOk<int> ? r.value : 0);
  }

  String get _first {
    final t = widget.name.trim();
    final i = t.indexOf(' ');
    return i < 0 ? t : t.substring(0, i);
  }

  @override
  Widget build(BuildContext context) {
    final n = _shares ?? 0;
    return Dialog3D(
      tone: OutingLook.tone(widget.kind),
      title: OutingStrings.removeTitle(_first),
      body: OutingStrings.removeLine(widget.kind),
      note: n > 0 ? SharingStrings.removeShares(_first, n) : null,
      titleSize: 22,
      secondaryNeutral: true,
      primaryLabel: OutingStrings.remove,
      primaryDanger: true,
      primaryKey: RemoveMemberDialog.confirmKey,
      onPrimary: () => Navigator.of(context).pop(true),
      secondaryLabel: OutingStrings.cancel,
      onSecondary: () => Navigator.of(context).pop(false),
    );
  }
}
