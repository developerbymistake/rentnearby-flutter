import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Only the old-target mapping of a push or inbox row names the removed chat page.
const _chatRouteAllowed = [
  'lib/services/notification_service.dart',
  'lib/config/app_routes.dart',
];

const _renderOnly = {
  "'contact_request'": <String>[],
  "'schedule_proposal'": <String>[],
  // The plan / event group chat (outing page) is a new chat, not the removed enquiry chat.
  'Open chat': ['lib/features/outings/outing_strings.dart'],
  'Propose a price': <String>[],
  'Request contact number': <String>[],
  'Schedule a visit': <String>[],
};

const _goneSymbols = [
  'openChatForEnquiry',
  'createOrGetConversation',
  'ChatPlusMenuSheet',
  'TripOwnerActionBar',
  'TripCounterSheet',
  'TripStripAction',
  'sendMessage(',
  'contact-response',
  'schedule-response',
  'TripStrings.openChat',
  'TripStrings.proposePrice',
  'TripChangeRequestSheet',
];

Map<String, String> _lib() => {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')))
        f.path.replaceAll(Platform.pathSeparator, '/'): f.readAsStringSync(),
    };

void main() {
  final lib = _lib();

  test('no chat send, create or enquiry chat entry is left in lib', () {
    final hits = <String>[
      for (final e in lib.entries)
        for (final s in _goneSymbols)
          if (e.value.contains(s)) '${e.key}: $s',
    ];
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('removed chat files are gone', () {
    for (final p in [
      'lib/widgets/chat_plus_menu_sheet.dart',
      'lib/screens/chat_conversation_screen.dart',
      'lib/widgets/chat_message_bubble.dart',
      'lib/widgets/trip_chat_cards.dart',
      'lib/widgets/trip_offer_cards.dart',
      'lib/widgets/stay_contact_share_card.dart',
      'lib/controllers/chat_controller.dart',
      'lib/models/conversation_model.dart',
      'lib/models/message_model.dart',
      'lib/models/question_template_model.dart',
      'lib/features/stay/enquiries/trip_owner_action_bar.dart',
      'lib/features/trip/widgets/trip_counter_sheet.dart',
      'lib/features/trip/widgets/trip_change_request_sheet.dart',
    ]) {
      expect(File(p).existsSync(), isFalse, reason: p);
    }
  });

  test('nothing but the old-target mapping names the removed chat route', () {
    final hits = <String>[
      for (final e in lib.entries)
        if (e.value.contains('AppRoutes.chatConversation') && !_chatRouteAllowed.contains(e.key)) e.key,
    ];
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('removed labels and send types appear only where old data renders', () {
    final hits = <String>[];
    _renderOnly.forEach((text, allowed) {
      for (final e in lib.entries) {
        if (e.value.contains(text) && !allowed.contains(e.key)) hits.add('${e.key}: $text');
      }
    });
    expect(hits, isEmpty, reason: hits.join('\n'));
  });

  test('stay detail has no Chat button', () {
    final src = lib['lib/features/stay/guest/stay_detail_screen.dart']!;
    expect(src.contains('onChat:'), isFalse);
    expect(src.contains('ChatController'), isFalse);
  });
}
