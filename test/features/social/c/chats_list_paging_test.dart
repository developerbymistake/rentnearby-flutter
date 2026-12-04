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

/// GET /chat/conversations answered page by page: the cursor is the page number. `q` is filtered as the server does it.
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
    final q = options.queryParameters['q'] as String?;
    final served = q == null
        ? pages
        : [
            [
              for (final page in pages)
                for (final row in page)
                  if ((row['otherPartyName'] as String).toLowerCase().contains(q.toLowerCase())) row,
            ],
          ];
    final next = index + 1 < served.length ? '${index + 1}' : null;
    return ResponseBody.fromString(
      jsonEncode({
        'data': {'items': served[index], 'hasMore': next != null, 'nextCursor': next},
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

Map<String, dynamic> _row(String id, {String name = 'Meera Joshi'}) => {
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

  testWidgets('the first page decides: its chats show, no further page is asked without a scroll, never "No chats"', (t) async {
    final api = owner([
      [for (var i = 0; i < 20; i++) _row('p0i$i')],
      [_row('real')],
    ]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(find.text(ChatsStrings.noChats), findsNothing);
    expect(find.text('hello p0i0'), findsOneWidget);
    expect(api.queries.map((q) => q['cursor']), [null]);
    expect(api.queries.every((q) => q['chatsOnly'] == true), isTrue);
    await disposeSocial(t);
  });

  testWidgets('an empty answer with no cursor says "No chats" after one request', (t) async {
    final api = owner([<Map<String, dynamic>>[]]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(api.queries.length, 1);
    expect(find.text(ChatsStrings.noChats), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('a search is answered by the server: one request with q, no page walking, "no matches" only after it', (t) async {
    final api = owner([
      for (var p = 0; p < 8; p++) [for (var i = 0; i < 20; i++) _row('p${p}i$i')],
      [_row('last', name: 'Zubin Rare')],
    ]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(api.queries.length, 1);
    await t.tap(find.byTooltip('Search'));
    await t.pump(const Duration(milliseconds: 500));
    await t.enterText(find.byType(TextField), 'zubin');
    await t.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('No matches'), findsNothing);
    await pumpAll(t);
    expect(api.queries.length, 2);
    expect(api.queries.last['q'], 'zubin');
    expect(api.queries.last['limit'], 20);
    expect(find.text('Zubin Rare'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'nobody');
    await pumpAll(t);
    expect(api.queries.length, 3);
    expect(find.text('No matches for "nobody"'), findsOneWidget);
    await disposeSocial(t);
  });

  testWidgets('the next 20 load on scroll only and the list stops at the end', (t) async {
    final api = owner([
      for (var p = 0; p < 3; p++) [for (var i = 0; i < 20; i++) _row('p${p}i$i')],
    ]);
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    expect(api.queries.length, 1);
    for (var drag = 0; drag < 4; drag++) {
      await t.drag(find.byType(ListView).last, const Offset(0, -6000));
      await pumpAll(t);
    }
    expect(api.queries.map((q) => q['cursor']), [null, '1', '2']);
    expect(find.text(PagingStrings.loadMoreFailed), findsNothing);
    await disposeSocial(t);
  });

  testWidgets('a failed next page offers a retry, is not asked again by itself, and retry continues', (t) async {
    final api = owner([
      [for (var i = 0; i < 20; i++) _row('p0i$i')],
      [_row('real')],
    ])
      ..failFrom = 1;
    await pumpSocial(t, const ChatsListScreen());
    await pumpAll(t);
    await t.drag(find.byType(ListView).last, const Offset(0, -6000));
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
