import 'package:bakhli/config/shell_kind.dart';
import 'package:bakhli/config/user_roles.dart';
import 'package:bakhli/controllers/auth_controller.dart';
import 'package:bakhli/controllers/chat_controller.dart';
import 'package:bakhli/controllers/report_controller.dart';
import 'package:bakhli/features/buddy/ledger/controllers/trip_balances_controller.dart';
import 'package:bakhli/features/buddy/ledger/data/ledger_api.dart';
import 'package:bakhli/features/buddy/ledger/models/ledger_models.dart';
import 'package:bakhli/features/buddy/ledger/widgets/earlier_payments.dart';
import 'package:bakhli/features/buddy/shared/buddy_result.dart';
import 'package:bakhli/screens/chats_list_screen.dart';
import 'package:bakhli/screens/my_filed_reports_screen.dart';
import 'package:bakhli/utils/keyset_page.dart';
import 'package:bakhli/utils/paged_list_controller.dart';
import 'package:bakhli/widgets/paged_footer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import '../../../journeys/fake_api.dart';
import '../../../support/buddy_render.dart';
import 'package:bakhli/services/hub_link.dart';
import '../../../support/real_phone.dart';
import '../../buddy/ledger/ledger_fixtures.dart';
import '../../explore/goldens/explore_golden_kit.dart';

Future<KeysetPage<String>> failingSecondPage(String? cursor, {bool force = false}) async {
  if (cursor != null) throw StateError('down');
  return KeysetPage<String>(items: ['a'], nextCursor: 'c2');
}

// The rows the paged lists added: the report count with more to come, the retry row and the chats failed-page row.
class _Ledger extends FakeLedgerApi {
  _Ledger(super.answers);

  @override
  Future<BuddyResult<EarlierPaymentsPage>> earlier(String tripId, String cursor) async => BuddyOk(EarlierPaymentsPage.fromJson({
        'items': [for (var i = 0; i < 3; i++) pay(aman, rahul, 1200 + i, state: 'Received', id: 'old$i', saidPaidAt: '2026-11-0${i + 1}T08:00:00Z', receivedAt: '2026-11-0${i + 2}T08:00:00Z', receivedBy: rahul)],
        'people': [],
        'nextCursor': null,
      }));
}

class _Reports extends ReportController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Auth extends AuthController {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _Chat extends ChatController {
  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Future<void> loadConversations({bool forceRefresh = false}) async {
    hasMoreConversations.value = true;
    moreConversationsFailed.value = true;
  }

  @override
  Future<void> loadMoreConversations() async {
    loadingMoreConversations.value = true;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    loadingMoreConversations.value = false;
  }
}

// The 3D art is decoded before a shot, whatever ran before.
Future<void> _art(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  useBuddyRenderScale();
  setUp(() => HubLink.instance.stateRx.value = HubLinkState.connected);
  tearDown(() {
    HubLink.instance.stateRx.value = HubLinkState.reconnecting;
    Get.reset();
  });

  for (final s in [small320, text13]) {
    testWidgets('report count with more pages at $s', (t) async {
      Get.testMode = true;
      installFakeApi([
        FakeRoute('GET', '/users/reports', (o) => {
              'items': [
                for (var i = 0; i < 20; i++)
                  {'id': 'r$i', 'listingId': 'l$i', 'listingType': 'Stay', 'reasonName': 'Wrong photos of the place', 'details': '', 'status': 'Pending', 'createdAt': '2026-11-01T00:00:00Z'},
              ],
              'nextCursor': 'c2',
            }),
      ]);
      Get.put<ReportController>(_Reports());
      await pumpPhone(t, const MyFiledReportsScreen(), size: s.size, textScale: s.text);
      await t.pumpAndSettle();
      expect(find.text('20+ REPORTS'), findsOneWidget);
      await _art(t);
      await frameShot(t, 'rows_reports', s);
    });

    testWidgets('retry row at $s', (t) async {
      final list = PagedListController<String>(fetch: failingSecondPage, idOf: (v) => v);
      await list.load();
      await list.loadMore();
      await pumpPhone(t, Scaffold(body: Column(children: [PagedFooter(controller: list)])), size: s.size, textScale: s.text);
      expect(find.byKey(PagedFooter.retryKey), findsOneWidget);
      await frameShot(t, 'rows_retry', s);
    });

    testWidgets('older payment rows at $s', (t) async {
      Get.testMode = true;
      final balances = TripBalances.fromJson({
        'tripId': tripId,
        'earlierCursor': 'start',
        'payments': [pay(aman, rahul, 500)],
        'people': [balanceOf(rahul, rahul, 0, 0), balanceOf(aman, rahul, 0, 0)],
      });
      Get.put<LedgerApi>(_Ledger([BuddyOk(balances)]));
      final c = TripBalancesController.acquire(tripId);
      addTearDown(() => TripBalancesController.release(tripId));
      await pumpPhone(t, Scaffold(body: ListView(children: [EarlierPayments(tripId: tripId, balances: balances)])), size: s.size, textScale: s.text);
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(c.earlier.value!.items, hasLength(3));
      await frameShot(t, 'rows_earlier_payments', s);
    });

    testWidgets('chats failed next page at $s', (t) async {
      Get.testMode = true;
      final auth = Get.put<AuthController>(_Auth());
      auth.shellKind.value = ShellKind.stayOwner;
      auth.roleKey.value = UserRoleKeys.stayOwner;
      Get.put<ChatController>(_Chat());
      await pumpPhone(t, const ChatsListScreen(), size: s.size, textScale: s.text);
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      expect(find.text("Couldn't load more. Tap to retry"), findsOneWidget);
      await _art(t);
      await frameShot(t, 'rows_chats_more', s);
    });
  }
}
