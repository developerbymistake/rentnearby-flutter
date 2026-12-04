import 'dart:async';

import 'package:bakhli/utils/keyset_page.dart';
import 'package:bakhli/utils/paged_list_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

KeysetPage<String> _page(List<String> items, [String? next]) => KeysetPage<String>(items: items, nextCursor: next);

/// A fetch whose every call waits until the test answers it.
class _Calls {
  final cursors = <String?>[];
  final forced = <bool>[];
  final waiting = <Completer<KeysetPage<String>>>[];

  Future<KeysetPage<String>> fetch(String? cursor, {bool force = false}) {
    cursors.add(cursor);
    forced.add(force);
    final c = Completer<KeysetPage<String>>();
    waiting.add(c);
    return c.future;
  }

  Future<void> answer(int call, List<String> items, [String? next]) async {
    waiting[call].complete(_page(items, next));
    await pumpEventQueue();
  }

  Future<void> fail(int call, Object error) async {
    waiting[call].completeError(error);
    await pumpEventQueue();
  }
}

PagedListController<String> _controller(_Calls calls, {bool Function(String)? visible}) =>
    PagedListController<String>(fetch: calls.fetch, idOf: (x) => x, visible: visible);

List<String> _rows(int from, int to) => [for (var i = from; i <= to; i++) 'r$i'];

void main() {
  test('45 rows walk to the end, 20 a page, a repeated row shown once', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    expect(c.state.value, PagedState.loading);
    await calls.answer(0, _rows(1, 20), 'c1');
    expect(c.state.value, PagedState.ready);
    unawaited(c.loadMore());
    unawaited(c.loadMore());
    expect(c.loadingMore.value, isTrue);
    expect(calls.cursors, [null, 'c1'], reason: 'one request at a time');
    await calls.answer(1, _rows(20, 39), 'c2');
    unawaited(c.loadMore());
    await calls.answer(2, _rows(40, 45));
    expect(c.items, _rows(1, 45));
    expect(c.hasMore, isFalse);
    expect(c.loadingMore.value, isFalse);
    await c.loadMore();
    expect(calls.cursors, [null, 'c1', 'c2']);
  });

  test('a stale answer is dropped after a new query', () async {
    final old = _Calls();
    final c = _controller(old);
    unawaited(c.load());
    final next = _Calls();
    c.setFetch(next.fetch);
    await next.answer(0, ['new'], 'n1');
    await old.answer(0, ['old'], 'o1');
    expect(c.items, ['new']);
    unawaited(c.loadMore());
    expect(next.cursors, [null, 'n1']);
  });

  test('refresh during a next page: that page is dropped and the flag is not left set', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    await calls.answer(0, ['a'], 'c1');
    unawaited(c.loadMore());
    unawaited(c.refresh());
    expect(c.loadingMore.value, isFalse);
    expect(c.items, ['a'], reason: 'rows stay until page 1 answers');
    unawaited(c.loadMore());
    expect(calls.cursors.length, 3, reason: 'no next page while page 1 is in flight');
    expect(calls.forced.last, isTrue);
    await calls.answer(1, ['late'], 'c9');
    await calls.answer(2, ['b'], 'c2');
    expect(c.items, ['b']);
    unawaited(c.loadMore());
    expect(calls.cursors.last, 'c2');
  });

  test('a failed refresh keeps the rows and the place in the list', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    await calls.answer(0, ['a'], 'c1');
    unawaited(c.refresh());
    await calls.fail(1, StateError('x'));
    expect(c.items, ['a']);
    expect(c.state.value, PagedState.ready);
    expect(c.error, isA<StateError>());
    unawaited(c.loadMore());
    expect(calls.cursors.last, 'c1');
  });

  test('a failed next page keeps the rows; only retry asks again', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    await calls.answer(0, ['a'], 'c1');
    unawaited(c.loadMore());
    await calls.fail(1, StateError('x'));
    expect(c.moreFailed.value, isTrue);
    expect(c.loadingMore.value, isFalse);
    expect(c.items, ['a']);
    await c.loadMore();
    expect(calls.cursors.length, 2);
    unawaited(c.retryMore());
    expect(calls.cursors.last, 'c1');
    await calls.answer(2, ['b']);
    expect(c.moreFailed.value, isFalse);
    expect(c.items, ['a', 'b']);
    expect(c.error, isNull);
  });

  test('page 1 failure: failed, or offline for a network error', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    await calls.fail(0, StateError('x'));
    expect(c.state.value, PagedState.failed);
    unawaited(c.load());
    await calls.fail(1, DioException(requestOptions: RequestOptions(path: '/x'), type: DioExceptionType.connectionError));
    expect(c.state.value, PagedState.offline);
    unawaited(c.load());
    await calls.fail(2, const PagedOffline());
    expect(c.state.value, PagedState.offline);
  });

  test('a page with nothing to show continues until a row appears', () async {
    final calls = _Calls();
    final c = _controller(calls, visible: (x) => !x.startsWith('closed'));
    unawaited(c.load());
    await calls.answer(0, ['closed1'], 'c1');
    expect(c.state.value, PagedState.loading, reason: 'never "empty" while there is more');
    await calls.answer(1, [], 'c2');
    await calls.answer(2, ['a'], 'c3');
    expect(c.items, ['a']);
    expect(c.state.value, PagedState.ready);
    unawaited(c.loadMore());
    await calls.answer(3, ['closed2'], 'c4');
    expect(c.loadingMore.value, isTrue);
    await calls.answer(4, ['b']);
    expect(c.items, ['a', 'b']);
    expect(calls.cursors, [null, 'c1', 'c2', 'c3', 'c4']);
  });

  test('a cursor equal to the one just sent ends the list', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    await calls.answer(0, ['a'], 'c1');
    unawaited(c.loadMore());
    await calls.answer(1, [], 'c1');
    expect(c.hasMore, isFalse);
    expect(c.loadingMore.value, isFalse);
    expect(calls.cursors.length, 2);
  });

  test('removing every row asks for the next page', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    await calls.answer(0, ['a'], 'c1');
    c.removeWhere((x) => x == 'a');
    await calls.answer(1, ['b']);
    expect(c.items, ['b']);
  });

  test('an answer after dispose changes nothing', () async {
    final calls = _Calls();
    final c = _controller(calls);
    unawaited(c.load());
    c.dispose();
    await calls.answer(0, ['a'], 'c1');
    expect(c.items, isEmpty);
    expect(calls.cursors.length, 1);
  });

  test('chained sources read as one list', () async {
    final sent = <String>[];
    PagedFetch<String> source(String name, Map<String?, KeysetPage<String>> pages) => (cursor, {bool force = false}) async {
          sent.add('$name:$cursor');
          return pages[cursor]!;
        };
    final c = PagedListController<String>(
      idOf: (x) => x,
      fetch: chainedFetch<String>([
        source('new', {null: _page(['n1'], 'x'), 'x': _page(['n2'])}),
        source('offered', {null: _page([])}),
        source('confirmed', {null: _page(['c1'])}),
      ]),
    );
    await c.load();
    while (c.hasMore) {
      await c.loadMore();
    }
    expect(c.items, ['n1', 'n2', 'c1']);
    expect(sent, ['new:null', 'new:x', 'offered:null', 'confirmed:null']);
  });
}
