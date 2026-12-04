import 'dart:convert';
import 'dart:typed_data';

import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/chat_controller.dart';
import 'package:bakhli/config/paging_strings.dart';
import 'package:bakhli/features/social/c/chat/chats_strings.dart';
import 'package:bakhli/screens/chats_list_screen.dart';
import 'package:bakhli/services/api_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../support/buddy_render.dart';
import 'social_c_test_kit.dart';

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Chat extends ChatController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

/// GET /chat/conversations answered page by page: the cursor is the page number.
class _Pages implements HttpClientAdapter {
  _Pages(this.pages);

  final List<List<Map<String, dynamic>>> pages;
  final List<Map<String, dynamic>> queries = [];
  int failFrom = 1 << 30;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    queries.add(Map.of(options.queryParameters));
    final index = int.parse('${options.queryParameters['cursor'] ?? 0}');
    if (index >= failFrom) return ResponseBody.fromString('{}', 500, headers: _json);
    final next = index + 1 < pages.length ? '${index + 1}' : null;
    return ResponseBody.fromString(
      jsonEncode({
        'data': {'items': pages[index], 'hasMore': next != null, 'nextCursor': next},
      }),
      200,
      headers: _json,
    );
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _row(String id, {String name = 'Meera Joshi', bool enquiryOnly = false}) => {
      'id': id,
      'listingType': 'Stay',
      'listingId': 'l$id',
      'listingTitle': 'Deodar Cottage',
      'otherPartyId': 'o$id',
      'otherPartyName': name,
      'isOwner': true,
      'status': 'Active',
      'lastMessageAt': '2026-11-26T08:00:00Z',
      'lastMessagePreview': 'hello $id',
      'unreadCount': 0,
      if (enquiryOnly) 'tripEnquiry': {'id': 'e$id', 'status': 'Asked'},
      if (enquiryOnly) 'hasChat': false,
    };

void main() {
  useBuddyRenderScale();
  tearDown(Get.reset);

  _Pages owner(List<List<Map<String, dynamic>>> pages) {
    Get.testMode = true;
    ApiService.init();
    final api = _Pages(pages);
    ApiService.dio.httpClientAdapter = api;
    final auth = Get.put<AuthController>(_Auth());
    auth.shellKind.value = ShellKind.stayOwner;
    auth.roleKey.value = UserRoleKeys.stayOwner;
    Get.put<ChatController>(_Chat());
    return api;
  }

  Future<void> pumpAll(WidgetTester t) async {
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a first page of enquiry-only rows with more pages never says "No chats": the older chat shows', (t) async {
    final api = owner([
      [for (var i = 0; i < 20; i++) _row('e$i', enquiryOnly: true)],
      [for (var i = 20; i < 40; i++) _row('e$i', enquiryOnly: true)],
      [_row('real')],
    ]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(find.text(ChatsStrings.noChats), findsNothing);
    expect(find.text('hello real'), findsOneWidget);
    expect(api.queries.map((q) => q['cursor']), [null, '1', '2']);
    expect(api.queries.every((q) => q['chatsOnly'] == true), isTrue);
    await disposeSocial(t);
  });

  testWidgets('only enquiry rows on every page: "No chats" only after the last page', (t) async {
    final api = owner([
      [_row('a', enquiryOnly: true)],
      [_row('b', enquiryOnly: true)],
    ]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(api.queries.length, 2);
    expect(find.text(ChatsStrings.noChats), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('a search never claims "no matches" while pages are unloaded: five pages, then "Show more" goes on', (t) async {
    final api = owner([
      for (var p = 0; p < 8; p++) [for (var i = 0; i < 20; i++) _row('p${p}i$i')],
      [_row('last', name: 'Zubin Rare')],
    ]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    await t.tap(find.byTooltip('Search'));
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byType(TextField), 'zubin');
    await pumpAll(t);
    expect(find.textContaining('No matches'), findsNothing);
    expect(api.queries.length, 6, reason: 'page 1 and five automatic pages');
    await t.tap(find.text(PagingStrings.showMore));
    await pumpAll(t);
    expect(find.textContaining('No matches'), findsNothing);
    expect(find.text('Zubin Rare'), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('forty pages and no match: no more than five pages without a tap', (t) async {
    final api = owner([for (var p = 0; p < 40; p++) [_row('p$p', enquiryOnly: true)]]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(api.queries.length, 6);
    expect(find.text(ChatsStrings.noChats), findsNothing);
    await t.tap(find.text(PagingStrings.showMore));
    await pumpAll(t);
    expect(api.queries.length, 11);
    await disposeSocial(t);
  });

  testWidgets('a failed next page offers a retry, is not asked again by itself, and retry continues', (t) async {
    final api = owner([
      [_row('a', enquiryOnly: true)],
      [_row('real')],
    ])
      ..failFrom = 1;
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(find.text(ChatsStrings.noChats), findsNothing);
    expect(find.text(PagingStrings.loadMoreFailed), findsOneWidget);
    final asked = api.queries.length;
    await pumpAll(t);
    expect(api.queries.length, asked);
    api.failFrom = 1 << 30;
    await t.tap(find.text(PagingStrings.loadMoreFailed));
    await pumpAll(t);
    expect(find.text('hello real'), findsOneWidget);
    await disposeSocial(t);
  });
}
