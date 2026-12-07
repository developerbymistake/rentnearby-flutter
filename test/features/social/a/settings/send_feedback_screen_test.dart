import 'package:bakhli/config/error_messages.dart';
import 'package:bakhli/design/design.dart';
import 'package:bakhli/features/buddy/shared/buddy_format.dart';
import 'package:bakhli/features/outings/outing_rules.dart';
import 'package:bakhli/features/social/a/settings/pages/send_feedback_screen.dart';
import 'package:bakhli/features/social/a/settings/settings_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../../support/buddy_render.dart';
import '../../../../support/five_sizes.dart';
import '../../../../support/page_keyboard_probe.dart';
import '../../shared/social_test_support.dart';

GradientPillButton _submit(WidgetTester t) => t.widget<GradientPillButton>(find.byKey(SendFeedbackScreen.submitKey));

void main() {
  useBuddyRenderScale();
  setUpAll(initSocialTestStorage);
  setUp(Get.reset);
  tearDown(Get.reset);

  testWidgets('P11: title, box, counter 2000 left, Submit grey until something is written', (t) async {
    installServer();
    await pumpSocial(t, const SendFeedbackScreen());
    expect(find.text(SettingsStrings.feedbackHead), findsOneWidget);
    expect(find.text(SettingsStrings.feedbackLeft(OutingRules.feedbackMax)), findsOneWidget);
    expect(_submit(t).enabled, isFalse);
    await t.enterText(find.byKey(SendFeedbackScreen.fieldKey), 'Hi');
    await t.pump();
    expect(_submit(t).enabled, isTrue);
    expect(find.text(SettingsStrings.feedbackLeft(OutingRules.feedbackMax - 2)), findsOneWidget);
  });

  testWidgets('too short shows the line and sends nothing; a good text sends text + one clientRequestId, toast', (t) async {
    final server = installServer();
    server.on('POST', '/social/feedback', {});
    await pumpSocial(t, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const SendFeedbackScreen())), child: const Text('go')))));
    await t.tap(find.text('go'));
    await settle(t);
    await t.enterText(find.byKey(SendFeedbackScreen.fieldKey), 'short');
    await t.pump();
    await t.tap(find.byKey(SendFeedbackScreen.submitKey));
    await settle(t);
    expect(find.text(SettingsStrings.feedbackTooShort(OutingRules.feedbackMin)), findsOneWidget);
    expect(server.calls('POST', '/social/feedback'), isEmpty);
    await t.enterText(find.byKey(SendFeedbackScreen.fieldKey), 'The plan page is clear and easy to use.');
    await t.pump();
    await t.tap(find.byKey(SendFeedbackScreen.submitKey));
    await settle(t);
    final body = server.calls('POST', '/social/feedback').single.data as Map;
    expect(body['text'], 'The plan page is clear and easy to use.');
    expect(body['clientRequestId'], isA<String>());
    expect(find.text(SettingsStrings.feedbackSent), findsOneWidget);
    expect(find.byKey(SendFeedbackScreen.fieldKey), findsNothing, reason: 'the page closes');
    await drain(t);
  });

  const typed = 'The plan page is clear and easy to use.';

  Future<SocialFakeServer> send(WidgetTester t, {required int status, required String type, Map<String, dynamic>? data, String text = typed}) async {
    final server = installServer();
    server.refuse('POST', '/social/feedback', status: status, type: type, data: data);
    await pumpSocial(t, const SendFeedbackScreen());
    await t.enterText(find.byKey(SendFeedbackScreen.fieldKey), text);
    await t.pump();
    await t.tap(find.byKey(SendFeedbackScreen.submitKey));
    await settle(t);
    return server;
  }

  String? inline(WidgetTester t) => t.widget<BigInputField>(find.byType(BigInputField)).errorText;

  testWidgets('a second send in a week shows the local date under the box and keeps the text', (t) async {
    const next = '2026-12-14T09:30:00.123456Z';
    final server = await send(t, status: 429, type: 'FeedbackTooSoon', data: {'nextAllowedAt': next, 'retryAfterSeconds': 604800});
    final line = 'You can send feedback once a week. Try again on ${BuddyFormat.dayMonth(DateTime.parse(next).toLocal())}.';
    expect(inline(t), line);
    expect(find.text(line), findsOneWidget);
    expect(find.text(typed), findsOneWidget);
    expect(server.calls('POST', '/social/feedback'), hasLength(1), reason: 'one request per tap');
    await drain(t);
  });

  testWidgets('the weekly line without a date says later', (t) async {
    await send(t, status: 429, type: 'FeedbackTooSoon');
    expect(inline(t), 'You can send feedback once a week. Try again later.');
    await drain(t);
  });

  testWidgets('the shared attempt limit is not shown as the weekly rule', (t) async {
    await send(t, status: 429, type: 'TooManyRequests');
    expect(inline(t), isNull);
    expect(find.text(ErrorMessages.limitLine(null)), findsOneWidget);
    expect(find.text(typed), findsOneWidget);
    await drain(t);
  });

  testWidgets('refused text says why under the box', (t) async {
    await send(t, status: 400, type: 'TextNotAllowed', data: {'field': 'text', 'reason': 'emoji'});
    expect(inline(t), SettingsStrings.feedbackSymbols);
    await drain(t);
  });

  testWidgets('a server side short text shows the short line', (t) async {
    await send(t, status: 400, type: 'TextNotAllowed', data: {'field': 'text', 'reason': 'short'});
    expect(inline(t), SettingsStrings.feedbackTooShort(OutingRules.feedbackMin));
    await drain(t);
  });

  testWidgets('a missing profile is named, not a plain could not send', (t) async {
    await send(t, status: 403, type: 'ProfileRequired');
    expect(find.text(ErrorMessages.completeProfile), findsOneWidget);
    expect(find.text(SettingsStrings.feedbackFailed), findsNothing);
    await drain(t);
  });

  testWidgets('symbols the server refuses cannot be typed', (t) async {
    installServer();
    await pumpSocial(t, const SendFeedbackScreen());
    await t.enterText(find.byKey(SendFeedbackScreen.fieldKey), 'a${String.fromCharCode(0x231A)}b${String.fromCharCode(0x23F0)}c${String.fromCharCode(0x1F7E0)}d');
    await t.pump();
    expect(t.widget<TextField>(find.byKey(SendFeedbackScreen.fieldKey)).controller!.text, 'abcd');
  });

  for (final size in const [Size(320, 568), Size(360, 640), Size(411, 891), Size(800, 1280)]) {
    for (final scale in const [1.0, pageProbeTextScale]) {
      testWidgets('keyboard per frame: header fixed, Submit rides the keyboard, caret visible (${sizeLabel(size)} @$scale)', (t) async {
        installServer();
        await pumpAtSize(t, const SendFeedbackScreen(), size, textScale: scale);
        await t.enterText(find.byKey(SendFeedbackScreen.fieldKey), List.filled(30, 'A long line of feedback.').join('\n'));
        await probePageKeyboardFrames(t, header: find.byKey(SendFeedbackScreen.headerKey), cta: find.byKey(SendFeedbackScreen.submitKey), field: find.byKey(SendFeedbackScreen.fieldKey));
      });
    }
  }

  for (final size in sevenSizes) {
    for (final scale in textScales) {
      testWidgets('P11 fits at ${sizeLabel(size)} @$scale', (t) async {
        installServer();
        await pumpAtSize(t, const SendFeedbackScreen(), size, textScale: scale);
        expect(t.takeException(), isNull);
      });
    }
  }
}
