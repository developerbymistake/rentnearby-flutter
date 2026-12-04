import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design/design.dart';
import '../../../utils/input_formatters.dart';
import '../data/outing_errors.dart';
import '../models/outing_join_models.dart';
import '../models/outing_models.dart';
import '../outing_look.dart';
import '../outing_strings.dart';
import 'requests_strings.dart';
import '../../../services/notification_service.dart';

/// Optional note before a join request. NOT referenced: the approved flow is one tap with `note: null` (R-U6); this sheet is
/// kept (spec 2.7) for frame J1 if the owner approves it (OPEN 7). The caller passes the send call with the note.
class JoinRequestSheet extends StatefulWidget {
  const JoinRequestSheet({super.key, required this.outing, required this.send});

  final Outing outing;
  final Future<OutingResult<JoinResult>> Function(String note) send;

  static const Key noteKey = ValueKey('join_note');
  static const Key sendKey = ValueKey('join_send');

  static Future<JoinResult?> show(BuildContext context, Outing outing, Future<OutingResult<JoinResult>> Function(String note) send) =>
      Sheet3D.show<JoinResult>(context, builder: (_) => JoinRequestSheet(outing: outing, send: send));

  @override
  State<JoinRequestSheet> createState() => _JoinRequestSheetState();
}

class _JoinRequestSheetState extends State<JoinRequestSheet> {
  final _note = TextEditingController();
  final _focus = FocusNode();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.send(_note.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case OutingOk<JoinResult>(:final value):
        Navigator.of(context).pop(value);
        NotificationService.askAtGoodMoment();
      case OutingErr<JoinResult>(:final failure):
        setState(() => _error = failure is OutingOffline ? OutingStrings.offlineAction : OutingStrings.couldNotSend);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.outing;
    final first = o.owner.firstName;
    final tone = OutingLook.tone(o.kind);
    return Sheet3D(
      tone: tone,
      title: OutingStrings.requestToJoin,
      centerTitle: false,
      largeTitle: true,
      size: SheetSize.form,
      footer: GradientPillButton(key: JoinRequestSheet.sendKey, tone: tone, label: OutingStrings.sendRequest, height: 56, loading: _busy, onTap: _busy ? null : _send),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(o.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: Ink3D.text(15, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
          Gap.v(16),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${RequestsStrings.noteLabel(first)} ', style: Ink3D.text(14, FontWeight.w600, Ink3D.title, letterSpacing: 0)),
              TextSpan(text: RequestsStrings.optional, style: Ink3D.text(14, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
            ]),
          ),
          Gap.v(8),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _focus.requestFocus,
            child: ListenableBuilder(
              listenable: _focus,
              builder: (_, field) => Container(
                padding: DS.sym(h: 16, v: 14),
                constraints: BoxConstraints(minHeight: DS.s(150)),
                decoration: BoxDecoration(
                  color: DesignColors.surface,
                  borderRadius: DS.circular(18),
                  border: Border.all(color: _focus.hasFocus ? tone.g2 : DesignColors.brandButton, width: DS.s(2)),
                  boxShadow: FlowLook.input(),
                ),
                child: field,
              ),
              child: TextField(
                key: JoinRequestSheet.noteKey,
                controller: _note,
                focusNode: _focus,
                enabled: !_busy,
                maxLines: 6,
                minLines: 4,
                inputFormatters: [...noEmojiInputFormatters, LengthLimitingTextInputFormatter(RequestsStrings.noteMax)],
                style: Ink3D.text(14.5, FontWeight.w400, Ink3D.body, height: 1.45, letterSpacing: 0),
                decoration: const InputDecoration(isCollapsed: true, filled: false, contentPadding: EdgeInsets.zero, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, disabledBorder: InputBorder.none),
              ),
            ),
          ),
          Gap.v(6),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _note,
            builder: (_, v, _) => Row(
              children: [
                Expanded(child: Text(RequestsStrings.noteSeen(first), style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0))),
                Text(RequestsStrings.counter(v.text.characters.length, RequestsStrings.noteMax), style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0)),
              ],
            ),
          ),
          if (_error != null) ...[
            Gap.v(10),
            Text(_error!, textAlign: TextAlign.center, style: Ink3D.text(13, FontWeight.w600, Form3D.error, height: 1.4, letterSpacing: 0)),
          ],
        ],
      ),
    );
  }
}
