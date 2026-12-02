import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../../../design/design.dart';
import '../../../../../utils/app_toast.dart';
import '../../../../buddy/shared/buddy_result.dart';
import '../../../../outings/outing_rules.dart';
import '../../../../trip/widgets/trip_plan_header.dart';
import '../../../shared/data/social_me_api.dart';
import '../../../shared/social_strings.dart';
import '../../profile/profile_look.dart';
import '../settings_strings.dart';

/// P11: one box with a counter (2000), Submit pinned above the keyboard (header and title never move). One
/// `clientRequestId` per screen, kept across retries.
class SendFeedbackScreen extends StatefulWidget {
  const SendFeedbackScreen({super.key, this.api = const SocialMeApi()});

  final SocialMeApi api;

  static const Key fieldKey = ValueKey('feedback_field');
  static const Key submitKey = ValueKey('feedback_submit');
  static const Key headerKey = ValueKey('feedback_header');
  static const Key counterKey = ValueKey('feedback_counter');

  @override
  State<SendFeedbackScreen> createState() => _SendFeedbackScreenState();
}

class _SendFeedbackScreenState extends State<SendFeedbackScreen> {
  final _ctrl = TextEditingController();
  final String _clientRequestId = const Uuid().v4();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _ctrl.text.trim();
    if (_busy || text.isEmpty) return;
    if (text.length < OutingRules.feedbackMin) {
      setState(() => _error = SettingsStrings.feedbackTooShort(OutingRules.feedbackMin));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await widget.api.sendFeedback(text, clientRequestId: _clientRequestId);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case BuddyOk():
        AppToast.success(SettingsStrings.feedbackSent);
        await FlowKeyboard.closeAndSettle(context);
        if (mounted) Navigator.of(context).maybePop();
      case BuddyRefused(:final statusCode):
        AppToast.error(statusCode == 429 ? SettingsStrings.feedbackTooMany : SettingsStrings.feedbackFailed);
      case BuddyOffline():
        AppToast.error(SocialStrings.offline);
      case BuddyFailed():
        AppToast.error(SettingsStrings.feedbackFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = ProfileLook.tone;
    return Scaffold(
      backgroundColor: DesignColors.scaffold,
      resizeToAvoidBottomInset: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TripFlowHeader(key: SendFeedbackScreen.headerKey, title: SettingsStrings.feedbackTitle, onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
                padding: DS.gapInsets(l: 20, t: 24, r: 20, b: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(header: true, child: Text(SettingsStrings.feedbackHead, style: Ink3D.text(24, FontWeight.w700, Ink3D.title, height: 1.2, letterSpacing: 0))),
                    Gap.v(6),
                    Text(SettingsStrings.feedbackSub, style: Ink3D.text(15, FontWeight.w400, Ink3D.sub, letterSpacing: 0)),
                    Gap.v(16),
                    BigInputField(
                      controller: _ctrl,
                      fieldKey: SendFeedbackScreen.fieldKey,
                      tone: tone,
                      hint: SettingsStrings.feedbackHint,
                      maxLength: OutingRules.feedbackMax,
                      multiline: true,
                      errorText: _error,
                    ),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _ctrl,
                      builder: (_, v, _) => Padding(
                        padding: DS.gapInsets(t: 6, r: 4),
                        child: Text(
                          SettingsStrings.feedbackLeft(OutingRules.feedbackMax - v.text.length),
                          key: SendFeedbackScreen.counterKey,
                          textAlign: TextAlign.right,
                          style: Ink3D.text(12, FontWeight.w400, Ink3D.grey, letterSpacing: 0),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          PinnedFooter(
            child: Padding(
              padding: DS.gapInsets(l: 20, t: 12, r: 20, b: 12),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _ctrl,
                builder: (_, v, _) => GradientPillButton(
                  key: SendFeedbackScreen.submitKey,
                  tone: tone,
                  label: SettingsStrings.submit,
                  height: 60,
                  enabled: v.text.trim().isNotEmpty,
                  loading: _busy,
                  onTap: _submit,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
